import {
  decryptBlob,
  decryptRecord,
  deriveRecovery,
  deriveRecoveryKeys,
  encryptBlob,
  encryptRecord,
  generateDeviceKeys,
  generateRecoveryKey,
  loadSodium,
  newInviteSecret,
  newSpaceKey,
  openSealedSpaceKey,
  parseRecoveryKey,
  safetyCode,
  sealSpaceKey,
  signMessage,
  unwrapInvite,
  unwrapRecovery,
  verifySignature,
  wrapForInvite,
  wrapForRecovery,
} from './sync-crypto';

export interface SyncSelfTestReport {
  ok: boolean;
  /** libsodium 0.8 ships only a WebAssembly build, so a successful load means WASM. */
  backend: 'wasm';
  checks: Record<string, boolean>;
  /** Milliseconds for the slow-path operations, to size the UX. */
  timings: Record<string, number>;
}

/**
 * End-to-end round trip of every primitive in docs/PARTNER_SYNC.md §3 (phase 0 spike).
 * Runs in Node tests and, in development builds, inside the app's WebView.
 */
export async function runSyncSelfTest(
  now: () => number = () => performance.now(),
  options: { blobBytes?: number } = {},
): Promise<SyncSelfTestReport> {
  const timings: Record<string, number> = {};
  const time = async <T>(name: string, fn: () => T | Promise<T>): Promise<T> => {
    const start = now();
    const result = await fn();
    timings[name] = Math.round((now() - start) * 10) / 10;
    return result;
  };
  const s = await time('load', loadSodium);
  const checks: Record<string, boolean> = {};

  const alice = await time('deviceKeys', () => generateDeviceKeys(s));
  const bob = generateDeviceKeys(s);
  const spaceKey = newSpaceKey(s);

  checks['sealedKeyRoundTrip'] = equal(openSealedSpaceKey(s, sealSpaceKey(s, spaceKey, bob.boxPublicKey), bob), spaceKey);
  checks['sealedKeyWrongDevice'] = throws(() => openSealedSpaceKey(s, sealSpaceKey(s, spaceKey, bob.boxPublicKey), alice));

  const address = { spaceId: 'space-1', recordType: 'milestone', recordId: 'm-1', epoch: 1, version: '1792317600000-000000-0000abcd', deleted: false };
  const plaintext = JSON.stringify({ title: 'Notre anniversaire 💞', eventDate: '2024-06-14' });
  const record = encryptRecord(s, spaceKey, address, plaintext);
  checks['recordRoundTrip'] = decryptRecord(s, spaceKey, address, record) === plaintext;
  checks['recordMovedIsRejected'] = throws(() => decryptRecord(s, spaceKey, { ...address, recordId: 'm-2' }, record));
  checks['recordOtherEpochIsRejected'] = throws(() => decryptRecord(s, spaceKey, { ...address, epoch: 2 }, record));
  checks['recordWrongKeyIsRejected'] = throws(() => decryptRecord(s, newSpaceKey(s), address, record));
  // Rollback: an old ciphertext presented under a newer version, or a flipped tombstone.
  checks['recordReplayUnderNewVersionIsRejected'] = throws(() =>
    decryptRecord(s, spaceKey, { ...address, version: '1792317600001-000000-0000abcd' }, record),
  );
  checks['recordFlippedTombstoneIsRejected'] = throws(() => decryptRecord(s, spaceKey, { ...address, deleted: true }, record));

  const message = s.from_string('POST /records 1792317600');
  const signature = signMessage(s, message, alice);
  checks['signatureVerifies'] = verifySignature(s, message, signature, alice.signPublicKey);
  checks['signatureWrongKey'] = !verifySignature(s, message, signature, bob.signPublicKey);

  const secret = newInviteSecret(s);
  checks['inviteRoundTrip'] = equal(unwrapInvite(s, wrapForInvite(s, spaceKey, secret), secret), spaceKey);
  checks['inviteWrongSecret'] = throws(() => unwrapInvite(s, wrapForInvite(s, spaceKey, secret), newInviteSecret(s)));
  const codeA = safetyCode(s, secret, 'invite-1', alice, bob);
  checks['safetyCodeSymmetric'] = codeA === safetyCode(s, secret, 'invite-1', bob, alice) && /^\d{6}$/.test(codeA);
  const impostor = generateDeviceKeys(s);
  checks['safetyCodeDetectsSigningKeySwap'] = codeA !== safetyCode(s, secret, 'invite-1', alice, { ...bob, signPublicKey: impostor.signPublicKey });
  // The attack the server could mount: keep Bob's signing key, substitute its own encryption key.
  checks['safetyCodeDetectsEncryptionKeySwap'] = codeA !== safetyCode(s, secret, 'invite-1', alice, { ...bob, boxPublicKey: impostor.boxPublicKey });
  // Without the invite secret (which never reaches the server) the code is different.
  checks['safetyCodeNeedsInviteSecret'] = codeA !== safetyCode(s, newInviteSecret(s), 'invite-1', alice, bob);

  const recovery = generateRecoveryKey(s);
  const parsed = parseRecoveryKey(s, recovery.display.toLowerCase().replace(/0/g, 'o'));
  checks['recoveryFormat'] = /^([0-9A-HJKMNP-TV-Z]{5}-){7}[0-9A-HJKMNP-TV-Z]{5}$/.test(recovery.display);
  checks['recoveryParsesTolerantly'] = parsed !== null && equal(parsed, recovery.raw);
  const typo = recovery.display.slice(0, 3) + (recovery.display[3] === 'A' ? 'B' : 'A') + recovery.display.slice(4);
  checks['recoveryDetectsTypo'] = parseRecoveryKey(s, typo) === null;
  const derivation = deriveRecovery(s, recovery.raw);
  checks['recoveryRoundTrip'] = equal(unwrapRecovery(s, wrapForRecovery(s, spaceKey, derivation), deriveRecovery(s, parsed!)), spaceKey);
  checks['recoveryLookupStable'] = derivation.lookupId === deriveRecovery(s, recovery.raw).lookupId && derivation.lookupId.length === 32;
  const recoveryKeys = deriveRecoveryKeys(s, recovery.raw);
  const sealedForRecovery = sealSpaceKey(s, spaceKey, recoveryKeys.boxPublicKey);
  checks['recoveryV2RoundTrip'] = equal(openSealedSpaceKey(s, sealedForRecovery, recoveryKeys), spaceKey);

  const photo = s.randombytes_buf(options.blobBytes ?? 1_500_000);
  const blob = await time('encrypt1.5MB', () => encryptBlob(s, photo));
  const restored = await time('decrypt1.5MB', () => decryptBlob(s, blob));
  checks['blobRoundTrip'] = equal(restored, photo) && blob.chunks.length === Math.ceil(photo.length / (64 * 1024));
  // Run tamper/truncation/reorder checks on a small multi-chunk buffer so the test stays fast on slow CPUs.
  const smallBlob = blob.chunks.length <= 4 ? blob : encryptBlob(s, s.randombytes_buf(200_000));
  checks['blobTruncationRejected'] = throws(() => decryptBlob(s, { ...smallBlob, chunks: smallBlob.chunks.slice(0, -1) }));
  checks['blobReorderRejected'] = throws(() =>
    decryptBlob(s, { ...smallBlob, chunks: [smallBlob.chunks[1], smallBlob.chunks[0], ...smallBlob.chunks.slice(2)] }),
  );
  const tampered = smallBlob.chunks.map((c) => c.slice());
  tampered[2][10] ^= 1;
  checks['blobTamperRejected'] = throws(() => decryptBlob(s, { ...smallBlob, chunks: tampered }));

  return { ok: Object.values(checks).every(Boolean), backend: 'wasm', checks, timings };
}

function equal(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) return false;
  }
  return true;
}

function throws(fn: () => unknown): boolean {
  try {
    fn();
    return false;
  } catch {
    return true;
  }
}
