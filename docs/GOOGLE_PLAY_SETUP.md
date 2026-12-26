# Google Play Store Setup Guide (Harmonia)

Everything needed to create a new app in **Google Play Console** and ship Harmonia's first release (phone + optional Wear OS companion).

---

## 1. Before You Upload Your First AAB (Non-Reversible Decisions)

1. **Google Play Developer Account (Already Set Up)**
   - You already have an active Play Console account from **CodeRoute BE**, so skip account creation and go straight to **All apps → Create app**.
   - **Closed Testing note:** If your personal account was created after Nov 2023, each new app still requires **12 opted-in testers continuously for 14 days** on a Closed Testing track before unlocking Production.
2. **Finalize `applicationId` (Permanent Forever)**
   - Once you upload your very first `.aab` to Google Play Console, the Android package name (`applicationId`) **cannot be changed**.
   - Configured as **`com.matella.harmonia`** across `capacitor.config.ts`, `android/app/build.gradle`, `android/wear/build.gradle`, and all iOS targets (`PRODUCT_BUNDLE_IDENTIFIER` + App Group `group.com.matella.harmonia`).
3. **Trademark / Naming Check**
   - "Harmonia" is a working title (`docs/BRANDING.md`). Verify store availability and trademark registers (EUIPO / BOIP / WIPO / USPTO classes 9 & 42) before publishing publicly.
4. **Host the Privacy Policy URL (GitHub Pages — No Domain Needed)**
   - A ready-to-host standalone page is at `docs/privacy-policy.html` (English, French, Dutch).
   - Replace the `[contact email]` placeholder, enable **GitHub Pages** on `matella/Harmonia` (Settings → Pages → Deploy from `main` `/docs`, just like `code-route-be`), and use `https://matella.github.io/Harmonia/privacy-policy.html` in Play Console. Verify it returns HTTP 200 without login.

---

## 2. Create the App in Play Console

In **Google Play Console → All apps → Create app**:

| Field | Value |
|---|---|
| **App name** | `Harmonia: Our Time Together` (max 30 chars; 27 chars) |
| **Default language** | `English (United States) – en-US` |
| **App or game** | `App` |
| **Free or paid** | `Free` |
| **Declarations** | Accept Developer Program Policies + US export laws |

Category (under **Grow → Store presence → Store settings**):
- **App category:** `Lifestyle`
- **Tags:** `Relationships`, `Journal`, `Countdown` (optional, up to 5)
- **Store listing contact details:** Public support email (required); website & phone optional

---

## 3. Store Listing Copy (Ready to Paste)

Limits: Title **30**, Short description **80**, Full description **4,000** characters.
*(All drafts below are for the current offline release build where `USAGE_CONFIG = null` and `SYNC_CONFIG = null`. If you enable partner sharing or analytics later, update the description and Data safety per `docs/STORE_LISTING.md` and `docs/RELEASE_CHECKLIST.md`.)*

### English (`en-US` / `en-GB`)
- **App name (27/30):** `Harmonia: Our Time Together`
- **Short description (75/80):** `A private counter for your relationship, with dates, memories and widgets.`
- **Full description:**
  > Harmonia counts your time together and keeps your important dates close.
  >
  > - See how long you've been together in years, months and days, or in total days.
  > - Keep your anniversary, first date and other moments as dates, once or every year, with discreet reminders the day before.
  > - Save memories with a note and photos.
  > - Put your counter on your home screen with widgets, and on your Wear OS watch.
  > - Use it in English, French or Dutch.
  >
  > No account and no tracking. Everything stays on your phone. Lock the app with your phone's own unlock, export everything as a ZIP file, or delete it all at any time.

### Français (`fr-FR`)
- **App name (28/30):** `Harmonia : notre temps à deux` *(29 chars — fits ≤ 30)*
- **Short description (74/80):** `Un compteur privé pour votre couple, avec dates, souvenirs et widgets.`
- **Full description:**
   Harmonia compte le temps que vous avez partagé et garde vos dates importantes à portée de main.
  
   - Voyez depuis combien de temps vous êtes ensemble, en années, mois et jours, ou en jours au total.
   - Gardez votre anniversaire, votre premier rendez-vous et d'autres moments, une fois ou chaque année, avec des rappels discrets la veille.
   - Enregistrez des souvenirs avec une note et des photos.
   - Affichez votre compteur sur l'écran d'accueil avec des widgets, et sur votre montre Wear OS.
   - En français, en anglais ou en néerlandais.
  
   Aucun compte, aucun suivi. Tout reste sur votre téléphone. Verrouillez l'app avec le déverrouillage de votre téléphone, exportez tout en fichier ZIP, ou supprimez tout à tout moment.

### Nederlands (`nl-NL`)
- **App name (25/30):** `Harmonia: onze tijd samen`
- **Short description (75/80):** `Een privételler voor je relatie, met datums, herinneringen en widgets.`
- **Full description:**
  Harmonia telt de tijd die jullie samen hebben en houdt jullie belangrijke datums dichtbij.
    - Zie hoe lang jullie samen zijn, in jaren, maanden en dagen, of in dagen in totaal.
    - Zet jullie jubileum, eerste date en andere momenten erin, één keer of elk jaar, met discrete meldingen de dag ervoor.
    - Bewaar herinneringen met een notitie en foto's.
    - Zet je teller op je startscherm met widgets, en op je Wear OS-horloge.
    - In het Nederlands, Engels of Frans.

  Geen account, geen tracking. Alles blijft op je telefoon. Vergrendel de app met de ontgrendeling van je telefoon, exporteer alles als zip-bestand, of wis alles wanneer je wilt.

---

## 4. Graphic Assets & Screenshots

| Asset | Google Play Requirement | Status |
|---|---|---|
| **App icon** | 512 × 512 px, PNG, no alpha, ≤ 1 MB | Ready: `assets/store/play/icon-512.png` |
| **Feature graphic** | 1024 × 500 px, PNG/JPEG, no alpha, ≤ 15 MB | Ready: `assets/store/play/feature-graphic-1024x500.png` |
| **Phone screenshots** | 2–8 images, PNG/JPEG, 16:9 or 9:16, 320–3840 px (recommended: 1080 × 1920 or 1080 × 2400) | **To capture** on emulator/device (Home counter, Dates list, Memory detail, Home-screen widgets) using invented sample names/dates |
| **7" & 10" Tablet screenshots** | Optional (only required if promoting tablet support) | Optional |
| **Wear OS screenshots** | Required **only if** opting into the Wear OS release type: 1–8 images, 1:1 ratio, min 384 × 384 px, circular mask **not** pre-applied | **To capture** on Wear OS emulator/watch |

---

## 5. App Content Declarations (Policy → App content)

Fill these out in **Play Console → Monitor and improve → Policy and programs → App content**:

| Section | Answer (for current `USAGE_CONFIG = null`, `SYNC_CONFIG = null` build) |
|---|---|
| **Privacy policy** | Your hosted HTTPS URL for `docs/privacy-policy.html` |
| **App access** | `All functionality in my app is available without any access restrictions` (no login required) |
| **Ads** | `No, my app does not contain ads` |
| **Content rating (IARC)** | Category: `Utility, Productivity, Communication, or Other` → No violence, no sexual content, no profanity, no drugs, no gambling, no user-to-user chat/UGC sharing, no location sharing, no digital purchases → expected rating **PEGI 3 / Everyone** |
| **Target audience** | Select **13–15, 16–17, and 18 and over** (or **18 and over**). *Do NOT select under 13* unless intentionally opting into Google Play's Families Policy review. |
| **News app** | `No` |
| **COVID-19 contact tracing / status** | `No` |
| **Data safety** | **Does your app collect or share any of the required user data types?** → **No** *(all data stays locally on device; no analytics/sync configured; user can delete all data in-app under Settings › Privacy and data › Delete all data)*. |
| **Advertising ID** | `No` (app does not use `AD_ID`) |
| **Government apps** | `No` |
| **Financial features** | `My app doesn't provide any financial features` |
| **Health apps** | `My app does not have any health features` |

*(Reminder: if you later set `USAGE_CONFIG` or `SYNC_CONFIG`, revisit **Data safety** and `docs/privacy-policy.html` before uploading that build — see `docs/RELEASE_CHECKLIST.md`.)*

---

## 6. Upload Keystore & Building Signed Release AABs

Google Play uses **Play App Signing**: Google manages the final distribution signing key, and you sign uploads with your **Upload Key**.

### Step 1: Generate an upload keystore (once — back it up safely, NEVER commit it)

```bash
keytool -genkeypair -v \
  -keystore "$HOME/.android/harmonia-upload.jks" \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias harmonia-upload
```

### Step 2: Configure `~/.gradle/gradle.properties` (outside the repo)

Both `android/app/build.gradle` and `android/wear/build.gradle` read these four Gradle properties automatically:

```properties
HARMONIA_UPLOAD_STORE_FILE=C:/Users/<you>/.android/harmonia-upload.jks
HARMONIA_UPLOAD_STORE_PASSWORD=<your-store-password>
HARMONIA_UPLOAD_KEY_ALIAS=harmonia-upload
HARMONIA_UPLOAD_KEY_PASSWORD=<your-key-password>
```

### Step 3: Build the signed Android App Bundle (`.aab`)

```bash
# Sync web assets and build the signed phone AAB
bun run android:release
```

Output:
- `android/app/build/outputs/bundle/release/app-release.aab`

### Step 4: Wear OS Companion AAB (Optional)

If you also opt in to **Wear OS** in Play Console (**Test and release → Setup → Advanced settings → Form factors → + Add form factor → Wear OS**):

1. **Important:** Every `.aab` uploaded under the same `applicationId` must have a **unique `versionCode`**. Before building the Wear OS bundle, give `android/wear/build.gradle` a distinct `versionCode` (for example: phone `10001`, Wear OS `20001`).
2. Build with the same upload key:
   ```bash
   node scripts/gradle.mjs :wear:bundleRelease
   ```
   Output:
   - `android/wear/build/outputs/bundle/release/wear-release.aab`
3. Upload the Wear OS `.aab` on the **Wear OS only** release track (Play Console requires a Wear OS review and at least one 1:1 Wear OS screenshot).

---

## 7. First Release Track Order

1. **Internal testing** (instant rollout to up to 100 testers by email; verifies Play App Signing, install/upgrade, widgets, notifications, R8 release build).
2. **Closed testing** (required for 14 days with 12+ testers on personal accounts created after Nov 2023).
3. **Production** (roll out to 100% or staged rollout, e.g. 20% → 100%).
