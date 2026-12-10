import { beforeAll, describe, expect, it } from 'vitest';

import { bytes, openServer, version } from './pglite-server';

/** Regression tests for the review-hardening migration (20261026000000_review_hardening.sql). */
const users = {
  alex: '00000000-0000-4000-8000-00000000f101',
  sam: '00000000-0000-4000-8000-00000000f102',
  eve: '00000000-0000-4000-8000-00000000f103',
} as const;
const people = {
  alex: '00000000-0000-4000-8000-00000000f201',
  sam: '00000000-0000-4000-8000-00000000f202',
} as const;
const uuid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

let server: Awaited<ReturnType<typeof openServer>>;
let space: string;
const run = <R = Record<string, unknown>>(user: string, sql: string, params: unknown[] = []) =>
  server.as(user, () => server.q<R>(sql, params));

describe('review hardening (PGlite + Supabase shim)', () => {
  beforeAll(async () => {
    server = await openServer();
    await server.register(users.alex, 1);
    await server.register(users.sam, 2);
    await server.register(users.eve, 3);
    [{ space_id: space }] = await run<{ space_id: string }>(
      users.alex,
      `select * from create_space($1, $2)`,
      [bytes(9, 80), people.alex],
    );
  });

  it('denies direct INSERT into key_envelopes and enforces sealed/epoch constraints', async () => {
    const [{ id: alexDev }] = await run<{ id: string }>(users.alex, `select current_device_id() as id`);
    await expect(
      run(
        users.alex,
        `insert into key_envelopes (space_id, device_id, epoch, sealed) values ($1, $2, 2, $3)`,
        [space, alexDev, bytes(1, 80)],
      ),
    ).rejects.toThrow(/row-level security/);

    await expect(
      server.q(
        `insert into key_envelopes (space_id, device_id, epoch, sealed) values ($1, $2, 0, $3)`,
        [space, alexDev, bytes(1, 80)],
      ),
    ).rejects.toThrow(/check constraint/);

    await expect(
      server.q(
        `insert into key_envelopes (space_id, device_id, epoch, sealed) values ($1, $2, 99, $3)`,
        [space, alexDev, bytes(1, 16)],
      ),
    ).rejects.toThrow(/check constraint/);
  });

  it('rejects register_device retry with mismatched box_public_key and bad rebind secret length', async () => {
    await expect(
      run(users.alex, `select register_device($1, $2, 'ios', $3)`, [
        bytes(1, 32),
        bytes(99, 32),
        bytes(51, 32),
      ]),
    ).rejects.toThrow(/already registered/);

    const [{ id: alexDev }] = await run<{ id: string }>(users.alex, `select current_device_id() as id`);
    await expect(
      run(users.alex, `select rebind_device($1, $2, $3)`, [alexDev, bytes(51, 16), bytes(99, 32)]),
    ).rejects.toThrow(/not allowed/);
    await expect(
      run(users.alex, `select rebind_device($1, $2, $3)`, [alexDev, bytes(51, 32), bytes(99, 16)]),
    ).rejects.toThrow(/invalid credential/);
  });

  it('sets signer_device_id in finish_join and never overwrites a post-rotation envelope', async () => {
    const [{ id: invite }] = await run<{ id: string }>(users.alex, `select create_invite($1) as id`, [
      bytes(7, 72),
    ]);
    await run(users.sam, `select * from claim_invite($1, $2)`, [invite, people.sam]);
    await run(users.alex, `select approve_invite($1, null)`, [invite]);
    await run(users.sam, `select * from accept_invite($1)`, [invite]);

    const [{ id: samDev }] = await run<{ id: string }>(users.sam, `select current_device_id() as id`);
    // Simulate a rotation to epoch 2 having already sealed epoch 2 for Sam before Sam calls finish_join.
    await server.q(`update spaces set epoch = 2 where id = $1`, [space]);
    await server.q(
      `insert into key_envelopes (space_id, device_id, epoch, sealed) values ($1, $2, 2, $3)`,
      [space, samDev, bytes(42, 80)],
    );

    // Calling finish_join with target_epoch = 1 writes epoch 1 with signer_device_id = samDev.
    await run(users.sam, `select finish_join($1, $2, null, 1)`, [invite, bytes(11, 80)]);
    const env1 = await server.q<{ signer_device_id: string | null; sealed: Uint8Array }>(
      `select signer_device_id, sealed from key_envelopes where space_id = $1 and device_id = $2 and epoch = 1`,
      [space, samDev],
    );
    expect(env1).toHaveLength(1);
    expect(env1[0].signer_device_id).toBe(samDev);
    expect(env1[0].sealed[0]).toBe(11);

    // Calling finish_join with target_epoch = 2 does NOT overwrite the existing epoch 2 envelope.
    await run(users.sam, `select finish_join($1, $2, null, 2)`, [invite, bytes(99, 80)]);
    const env2 = await server.q<{ sealed: Uint8Array }>(
      `select sealed from key_envelopes where space_id = $1 and device_id = $2 and epoch = 2`,
      [space, samDev],
    );
    expect(env2[0].sealed[0]).toBe(42);
    // Out-of-range target_epoch is rejected.
    await expect(
      run(users.sam, `select finish_join($1, $2, null, 3)`, [invite, bytes(99, 80)]),
    ).rejects.toThrow(/epoch changed/);
    // Restore epoch = 1 for subsequent tests in this suite.
    await server.q(`update spaces set epoch = 1 where id = $1`, [space]);
  });

  it('caps purge ciphertext at 256 bytes and rejects inserting brand-new deleted rows when full', async () => {
    await expect(
      run(
        users.alex,
        `insert into records (space_id, record_type, record_id, version, epoch, nonce, ciphertext)
         values ($1, 'purge', $2, $3, 1, $4, $5)`,
        [space, uuid(900), version(Date.now()), bytes(1, 24), bytes(4, 300)],
      ),
    ).rejects.toThrow(/record too large/);

    await server.q(`update storage_settings set record_bytes_per_space = 1`);
    try {
      await expect(
        run(
          users.alex,
          `insert into records (space_id, record_type, record_id, version, epoch, deleted, nonce, ciphertext)
           values ($1, 'memory', $2, $3, 1, true, $4, $5)`,
          [space, uuid(901), version(Date.now()), bytes(1, 24), bytes(5, 500)],
        ),
      ).rejects.toThrow(/space full/);
    } finally {
      await server.q(`update storage_settings set record_bytes_per_space = 209715200`);
    }
  });

  it('does not burn rate limits on skipped stale or wrong-epoch writes', async () => {
    const id = uuid(902);
    const newer = version(Date.now() + 5_000);
    const older = version(Date.now());
    await run(
      users.alex,
      `insert into records (space_id, record_type, record_id, version, epoch, nonce, ciphertext)
       values ($1, 'milestone', $2, $3, 1, $4, $5)`,
      [space, id, newer, bytes(1, 24), bytes(2, 100)],
    );
    const before = await server.q<{ hits: number }>(
      `select hits from rate_counters where action = 'record'`,
    );
    const totalBefore = before.reduce((s, r) => s + r.hits, 0);

    // Stale write and wrong-epoch write are skipped before records_z_limits runs.
    await run(
      users.alex,
      `insert into records (space_id, record_type, record_id, version, epoch, nonce, ciphertext)
       values ($1, 'milestone', $2, $3, 1, $4, $5)
       on conflict (space_id, record_type, record_id) do update
         set version = excluded.version, ciphertext = excluded.ciphertext`,
      [space, id, older, bytes(1, 24), bytes(2, 100)],
    );
    await run(
      users.alex,
      `insert into records (space_id, record_type, record_id, version, epoch, nonce, ciphertext)
       values ($1, 'milestone', $2, $3, 99, $4, $5)`,
      [space, uuid(903), version(Date.now()), bytes(1, 24), bytes(2, 100)],
    );

    const after = await server.q<{ hits: number }>(
      `select hits from rate_counters where action = 'record'`,
    );
    const totalAfter = after.reduce((s, r) => s + r.hits, 0);
    expect(totalAfter).toBe(totalBefore);
  });

  it('reclaims incomplete partial blob uploads and cleans up expired metadata', async () => {
    const blobId = uuid(950);
    await run(users.alex, `select reserve_blob($1, $2)`, [blobId, 2 * 1024 * 1024 + 1]);
    // Only 1 of 3 parts uploaded; mark reservation old.
    await server.q(
      `insert into storage.objects (bucket_id, name, metadata) values ('photos', $1, $2)`,
      [`${space}/${blobId}/0`, JSON.stringify({ size: 16 * (65536 + 17) })],
    );
    await server.q(`update blobs set created_at = now() - interval '2 hours' where id = $1`, [blobId]);

    const [{ n: reclaimed }] = await server.q<{ n: number }>(
      `select release_stale_reservations('1 hour'::interval) as n`,
    );
    expect(reclaimed).toBe(1);
    expect(await server.q(`select id from blobs where id = $1`, [blobId])).toEqual([]);

    // Expired invite + old rate counter cleaned by cleanup_expired_metadata().
    const [{ id: expiredInvite }] = await run<{ id: string }>(
      users.alex,
      `select create_invite($1) as id`,
      [bytes(7, 72)],
    );
    await server.q(`update invites set expires_at = now() - interval '2 days' where id = $1`, [
      expiredInvite,
    ]);
    const [{ id: alexDev }] = await run<{ id: string }>(users.alex, `select current_device_id() as id`);
    await server.q(
      `insert into rate_counters (device_id, action, window_start, hits)
       values ($1, 'old:test', now() - interval '3 days', 1)`,
      [alexDev],
    );
    const [cleaned] = await server.q<{ expired_invites: number; old_rate_counters: number }>(
      `select * from cleanup_expired_metadata('1 day'::interval)`,
    );
    expect(cleaned.expired_invites).toBeGreaterThanOrEqual(1);
    expect(cleaned.old_rate_counters).toBeGreaterThanOrEqual(1);
  });
});
