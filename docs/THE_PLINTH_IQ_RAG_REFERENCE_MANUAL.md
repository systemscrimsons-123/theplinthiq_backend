# THE PLINTH IQ (CURATO MATRIX) — OFFICIAL CHATBOT & RAG KNOWLEDGE BASE
**Document Version:** 1.0.0  
**Target Audience:** RAG Vector Databases, LLM Agents, Developers, Customer Support, End Users  
**System Architecture:** NestJS 10, Prisma ORM 5.22, PostgreSQL (with PL/pgSQL Triggers), Cloudflare R2 / AWS S3, Nodemailer SMTP  
**Platform Domain:** Curated Fine Art Network, Institutional Opportunities, Private Viewing Rooms (PVR), Controlled Art Interaction  

---

## 1. SYSTEM OVERVIEW & CORE PHILOSOPHY

### 1.1 What is THE PLINTH IQ?
**THE PLINTH IQ** (internally designated as *Curato Matrix*) is an exclusive, invitation- and curation-governed digital ecosystem created to connect the global fine art community:
1. **Artists** (Emerging, Mid-Career, and Established visual artists)
2. **Galleries** (Commercial, Pop-Up, Digital, Artist-Run, and Non-Profit Spaces)
3. **Art Professionals** (Curators and Art Advisors)
4. **Collectors** (Private Collectors, Patrons, and Institutional Acquirers)
5. **Platform Administrators** (Curation Committee and Compliance Staff)

### 1.2 Core Architectural Principles & Anti-Noise Philosophy
Unlike mass-market social networks (e.g., Instagram) or transactional e-commerce marketplaces (e.g., Saatchi Art, Artsy), THE PLINTH IQ is architected around **governed interaction**, **curatorial gatekeeping**, and **absolute privacy**:
- **No Unsolicited Direct Outreach by Artists:** Artists cannot spam collectors, galleries, or curators with unsolicited direct messages. Outreach to institutions is strictly structured through published Opportunities (Open Calls/Briefs).
- **The Interaction Permission Matrix:** All peer-to-peer outreach between roles is enforced at both the API and database levels (e.g., Gallery to Artist is open; Collector to Artist is request-only; Artist to Collector is strictly blocked).
- **Two-Tiered Contact Masking:** Personal contact data (two emails, two phone numbers) is masked by default (`j***e@domain.com`, `+91******10`). Contact data is unmasked only when an interaction request is formally accepted or through an audited contact reveal.
- **Collector Pseudonymity:** Collectors are pseudonymous by default (`isPseudonymous = true`). High-Net-Worth individuals and private patrons can discover art, create moodboards, and initiate patron briefs without exposing their legal identities.
- **Capped Monthly Pitch Quotas:** Artists receive a strictly enforced allowance of **3 official pitches per calendar month** (tracked and consumed atomically via PostgreSQL database functions) to prevent indiscriminate applications and maintain exceptionally high submission quality.
- **Private Viewing Rooms (PVR):** Unreleased, confidential, or high-value artworks remain hidden from public discovery. Collectors, curators, and gallerists must submit a formal PVR request, which the artist may accept (granting blanket or artwork-specific access with optional expiration and condition reports).

---

## 2. USER ROLES & PERMISSIONS TAXONOMY

THE PLINTH IQ recognizes five distinct roles in the `UserRole` enumeration:

```
                  ┌─────────────────────────────────────────┐
                  │                 ADMIN                   │
                  │  (Superuser, KYC Review, System Config) │
                  └────────────────────┬────────────────────┘
                                       │
        ┌──────────────────────────────┼──────────────────────────────┐
        ▼                              ▼                              ▼
┌──────────────┐               ┌──────────────┐               ┌──────────────┐
│   GALLERY    │               │  COLLECTOR   │               │   CURATOR/   │
│ (Brick/Mortar│               │(Pseudonymous,│               │ ART ADVISOR  │
│ Pop-up, Non- │               │ Patrons,     │               │(Art Prof.,   │
│ Profit Space)│               │ Moodboards)  │               │ Shortlists)  │
└───────┬──────┘               └──────┬───────┘               └──────┬───────┘
        │                             │                              │
        │                             │                              │
        └──────────────────────► ┌────▼───┐ ◄────────────────────────┘
                                 │ ARTIST │
                                 └────────┘
```

### 2.1 Artist (`artist`)
- **Profile:** Full legal name, working name, profile photo, banner, city, state/region, country, career stage, website, social links, artist statement, biography, representation status, availability status, current focus, preferred locations, and downloadable CV document.
- **Portfolio Limits:** Maximum **10 public artworks** enforced by database trigger (`trg_portfolio_public_limit`). Additional private works can be stored for PVR (Private Viewing Room) sessions.
- **Aesthetic Tags:** Maximum **10 aesthetics** enforced by database trigger (`trg_artist_aesthetic_limit`).
- **Pitching Allowance:** Maximum **3 official pitches per calendar month** via atomic function `consume_pitch_allowance`. Unused allowances do not roll over.
- **Outreach Constraints:** Cannot initiate direct Requests to any user role. Can only pitch to published briefs (Open Calls from Galleries, Curatorial Briefs from Curators, or Patronage Briefs from Collectors).

### 2.2 Gallery (`gallery`)
- **Profile:** Gallery name, alternate/trading name (AKA), director details, space type (`digital`, `commercial_brick_mortar`, `hybrid_pop_up`, `non_profit_project_space`, `artist_run_space`), year established, physical locations, director verified email, ethos statement, mission statement, represented artists count, open call status (`accepting_pitches`, `reviewing_portfolios_closed`, `invite_only`), visit policy enabled, and direct outreach enabled.
- **Capabilities:**
  - Publish `gallery_open_call` briefs.
  - Review submitted pitches: transition status (`under_review`, `shortlisted`, `accepted`, `declined`), add internal curator notes.
  - Maintain an official Gallery Roster of represented artists with representation types (exclusive / non-exclusive) and status (`active`, `pending`, `inactive`).
  - Publish gallery exhibitions with participating artists, dates, and media.
  - Send direct requests to Artists (`pvr`, `enquiry`, `visit`).

### 2.3 Art Professional (`art_professional`)
- **Sub-Types:** Curator (`curator`) or Art Advisor (`art_advisor`).
- **Profile:** Display name, working name, photo, organization, job title, years of experience, biography, background text, motivations, current focus, and regional taxonomy preferences.
- **Preferences:** Targeted career stages (`emerging`, `mid_career`, `established`), scale ranges (`small`, `medium`, `large`), preferred mediums, and preferred locations.
- **Capabilities:**
  - Publish `curatorial_brief` opportunities (institutional exhibitions, biennale scouting, residency open calls).
  - Review and shortlist pitches submitted to curatorial briefs.
  - Create and manage curated **Shortlists** of artists with personal notes (restricted to Art Professionals by DB trigger `trg_shortlist_owner_role`).
  - Send direct requests to Artists (`pvr`, `enquiry`, `visit`, `introduction`) and Galleries (`pvr`, `enquiry`, `visit`, `introduction`).

### 2.4 Collector (`collector`)
- **Profile:** Display handle (e.g. `@avant_garde_vault`), real name (confidential), avatar photo, bio, location, collector type, collecting era, spatial contexts, collecting intent (`supporting_emerging`, `institutional_acquisition`, `meeting_artists_directly`, `discovering_unrepresented_talent`), and career stage preferences.
- **Privacy Mode:** Pseudonymous by default (`isPseudonymous = true`). Real name and private contact information are concealed from public directories.
- **Capabilities:**
  - Create and manage private **Collections** (moodboards and thematic artwork groupings).
  - Publish non-commercial `patronage_brief` opportunities (restricted to: `Residency Space`, `Public Installation Funding`, or `Private Pop-Up Exhibition`).
  - Initiate requests to Artists and Galleries (`introduction`, `pvr`, `visit`).
  - Automated Onboarding Activation: Collectors bypass manual curation verification and are activated immediately upon completing onboarding.

### 2.5 Administrator (`admin`)
- **Capabilities:**
  - Review, approve, or reject identity verification dossiers (`VerificationSubmission`).
  - Modify user account status (`active`, `inactive`, `pending_verification`) and verification status (`verified`, `rejected`, `unverified`).
  - Override or update Interaction Permission Matrix rules.
  - Moderate published briefs, pitches, and request disputes.
  - Review platform KPIs (membership growth, pitches, PVR grants, visits, 30-day conversion trends).
  - Access system audit logs (`AdminAction` and `EngagementEvent`).

---

## 3. THE INTERACTION PERMISSION MATRIX

The Interaction Permission Matrix is the central governance policy of THE PLINTH IQ. It regulates all communication and request initiation between user roles.

### 3.1 Interaction Modes
- `open`: Direct requests can be sent freely between these roles for permitted request types.
- `request_only`: Formal requests must be submitted and approved before any direct communication thread is unlocked.
- `pitch_only`: No direct outreach allowed. The initiating party can only submit a structured proposal/pitch in response to a published brief.
- `blocked`: No communication or request initiation is permitted under any circumstances.

### 3.2 Master Policy Matrix Table

| Sender Role (`fromRole`) | Recipient Role (`toRole`) | Interaction Mode | Permitted Request Types | Notes & Rationale |
| :--- | :--- | :--- | :--- | :--- |
| **artist** | **artist** | `blocked` | *None* | Prevents network clutter and artist-to-artist solicitation. |
| **artist** | **gallery** | `pitch_only` | *None* | Artists cannot cold-message galleries. Must apply via published Open Calls. |
| **artist** | **art_professional** | `blocked` | *None* | Artists cannot solicit curators directly outside curatorial briefs. |
| **artist** | **collector** | `blocked` | *None* | Absolute protection of collector privacy against unsolicited sales pitches. |
| **gallery** | **artist** | `open` | `pvr`, `enquiry`, `visit` | Galleries can reach out to scout talent, request studio visits, or view PVRs. |
| **gallery** | **gallery** | `blocked` | *None* | Direct competitor solicitation blocked. |
| **gallery** | **art_professional**| `blocked` | *None* | Galleries cannot send uninvited requests to curators via this channel. |
| **gallery** | **collector** | `blocked` | *None* | Galleries cannot directly solicit collectors; collectors initiate inquiries. |
| **art_professional** | **artist** | `open` | `pvr`, `enquiry`, `visit`, `introduction` | Curators have broad access to discover and engage artists. |
| **art_professional** | **gallery** | `open` | `pvr`, `enquiry`, `visit`, `introduction` | Curators can liaise with galleries regarding represented works. |
| **art_professional** | **art_professional**| `blocked` | *None* | Intra-professional solicitation restricted. |
| **art_professional** | **collector** | `blocked` | *None* | Curators cannot cold-message collectors. |
| **collector** | **artist** | `request_only`| `introduction`, `pvr`, `visit` | Collectors can request studio visits, introductions, or private room viewings. |
| **collector** | **gallery** | `request_only`| `introduction`, `pvr`, `visit` | Collectors can enquire about gallery works and request private viewing access. |
| **collector** | **art_professional**| `blocked` | *None* | Direct collector-to-curator requests blocked. |
| **collector** | **collector** | `blocked` | *None* | Intra-collector solicitation blocked. |
| **admin** | *Any Role* | `open` | *All* | Platform administrators possess unrestricted access. |

---

## 4. AUTHENTICATION, ONBOARDING & VERIFICATION LIFECYCLE

```
[ User Signs Up ] ──► Status: pending_verification ──► Verification Email Dispatched
                                │
                        [ Clicks Link / Submits Token ]
                                │
                                ▼
                       Email Verified (emailVerifiedAt != null)
                                │
                     [ Completes Role Onboarding ]
                                │
        ┌───────────────────────┴───────────────────────┐
        ▼                                               ▼
[ Role == collector ]                     [ Role in (artist, gallery, art_prof) ]
        │                                               │
Auto-activated:                                 Evidence Submitted:
status = active                                 decision = pending
verificationStatus = verified                   status = active (onboarding done)
                                                verificationStatus = pending
                                                        │
                                                [ Admin Review Queue ]
                                                        │
                                        ┌───────────────┴───────────────┐
                                        ▼                               ▼
                                  [ Approved ]                    [ Rejected ]
                                  status = active                 status = inactive / unverified
                                  verificationStatus = verified   verificationStatus = rejected
```

### 4.1 Signup & Email Verification
1. **Endpoint:** `POST /api/auth/signup`
2. **Initial State:**
   - `status`: `pending_verification`
   - `verificationStatus`: `unverified`
   - `emailVerifiedAt`: `null`
   - `onboardingCompleted`: `false`
3. **Token Dispatch:** An email token is generated and delivered to `email1` via Nodemailer SMTP.
4. **Verification Action:**
   - Link format: `GET /api/auth/verify-email?token=<token>&activate=true`
   - Payload format: `POST /api/auth/verify-email` with `{ "token": "<token>" }`
5. **Login Gatekeeping:** Users **cannot log in** until `emailVerifiedAt` is populated and their status is neither `pending_verification` nor `inactive`.

### 4.2 Onboarding Flows by Role

#### Artist Onboarding (`POST /api/onboarding/artist`)
- **Required Data:** Full name, working name, city, state/region, country, career stage, artist statement, biography, representation status, availability status.
- **Taxonomy Associations:** Mediums, Material tags, Scale ranges, Aesthetics (max 10), Platform intents (`open_to_gallery_representation`, `seeking_group_shows`, etc.).
- **Portfolio & CV:** Upload initial portfolio items (with images, titles, dimensions) and CV records (exhibitions, awards, residencies).
- **Evidence Submission:** ID document URL, institutional evidence links, or portfolio reference URL.
- **Result:** Sets `onboardingCompleted = true`, creates a `VerificationSubmission` record with `decision = 'pending'`, and sets `verificationStatus = 'pending'`.

#### Gallery Onboarding (`POST /api/onboarding/gallery`)
- **Required Data:** Gallery name, also known as, space type, year established, director name, director email, ethos statement, mission statement, primary physical address, target career stages, and featured mediums.
- **Roster & Evidence:** Initial artist names and business license / corporate proof.
- **Result:** Sets `onboardingCompleted = true` and queues profile for curation committee review.

#### Art Professional Onboarding (`POST /api/onboarding/art-professional`)
- **Required Data:** Sub-type (`curator` or `art_advisor`), display name, working name, organization, job title, years of experience, professional statement, curatorial focus.
- **Preferences:** Preferred career stages, scale, mediums, and taxonomy interests.
- **Evidence:** Institutional credentials, curatorial catalogues, or professional website.

#### Collector Onboarding (`POST /api/onboarding/collector`)
- **Required Data:** Display handle (pseudonym), real name, city, country, privacy tier (`public`, `anonymous`), collecting intent, collecting era, spatial contexts.
- **Instant Activation Rule:** Because collectors are buyers and patrons (not suppliers), completing onboarding automatically sets `onboardingCompleted = true`, `status = 'active'`, and `verificationStatus = 'verified'`. No manual verification queue review is required.

### 4.3 Curation Gatekeeping & Admin Verification Queue
- Submissions are reviewed via `GET /api/verification/queue?status=pending`.
- Administrators inspect evidence documents, institutional history, and portfolio authenticity.
- **Decision:** `PATCH /api/verification/:submissionId/decision`
  - When `decision = 'verified'`: User `status` becomes `active` and `verificationStatus` becomes `verified`. A confirmation email is dispatched.
  - When `decision = 'rejected'`: Reviewer notes are recorded, user `verificationStatus` becomes `rejected`, and an explanatory email is dispatched.

---

## 5. PRIVATE VIEWING ROOMS (PVR) & WORKFLOW

### 5.1 What is a Private Viewing Room?
A **Private Viewing Room (PVR)** is an encrypted, access-controlled virtual exhibition room where artists can store and present private, unreleased, high-value, or reserved artworks to verified prospective buyers, galleries, or curators without making them public.

### 5.2 PVR Lifecycle & Security Constraints
1. **Public vs. Private Portfolios:**
   - Artworks with `isPublic = true` appear in public directories (maximum 10 public works allowed per artist).
   - Artworks with `isPublic = false` are only visible in a PVR session to approved recipients.
2. **Access Initiation:**
   - Galleries, Art Professionals, and Collectors submit a request with `requestType = 'pvr'` (`POST /api/requests`).
   - The requester may optionally request access to specific artwork IDs (`portfolioItemIds`).
3. **Grant Creation:**
   - The artist receives the request in their incoming queue (`GET /api/requests/received`).
   - When the artist accepts the request (`PATCH /api/requests/:id/respond` with `{ "status": "accepted" }`):
     - A database trigger validates that the request is of type `pvr` and status `accepted`.
     - A `PvrAccessGrant` is created with a `grantedAt` timestamp.
     - An originating 1-on-1 private `Thread` is automatically spawned between the artist and requester.
     - Specific artworks can be restricted or updated via `POST /api/requests/:id/pvr/artworks`.
4. **Shared Documents & Condition Reports:**
   - Artists can attach condition reports, authenticity certificates, high-res provenance documents, or PDFs via `POST /api/requests/:id/pvr/documents`.
5. **Session Resolution & Termination:**
   - The requester accesses the PVR room via `GET /api/requests/pvr/session/:sessionId`.
   - The artist can record private session notes (`PATCH /api/requests/:id/pvr/notes`).
   - The session can be revoked or concluded by setting `completedAt` or `revokedAt` (`PATCH /api/requests/:id/pvr/status`).

---

## 6. OPPORTUNITIES, BRIEFS & THE PITCH SYSTEM

The Opportunities module facilitates institutional collaboration without open solicitation spam.

### 6.1 Brief Types & Author Scoping
Brief creation is strictly role-scoped. Attempting to create an unauthorized brief type throws a `ForbiddenException`:

| Role | Permitted Brief Type (`briefType`) | Permitted Opportunity Types |
| :--- | :--- | :--- |
| **gallery** | `gallery_open_call` | Solo Exhibition, Group Exhibition, Representation Open Call, Art Fair Booth |
| **art_professional** | `curatorial_brief` | Curated Group Show, Biennale Pavilion, Institutional Research, Residency |
| **collector** | `patronage_brief` | **Must be strictly non-commercial:** `Residency Space`, `Public Installation Funding`, or `Private Pop-Up Exhibition` |

### 6.2 Pitch Submission & Monthly Allowance Quota
- **Monthly Limit:** Every artist is allocated **3 pitches per calendar month**.
- **Atomic Enforcement:** The database function `consume_pitch_allowance(artist_id)` executes with an explicit row-level lock (`FOR UPDATE`) on the `artist_pitch_allowances` table.
- **Limit Exceeded:** If an artist attempts to submit a 4th pitch within the same calendar month, the database function raises an exception: `"Monthly pitch limit of 3 reached for artist <id>"`, returning a `422 Unprocessable Entity` or `400 Bad Request`.
- **Draft Pitches (`status = 'saved'`):** Artists can save draft proposals with statement and portfolio items (`isDraft = true`). Saving a draft **does not consume** the monthly allowance. The allowance is consumed only when the pitch is officially submitted (`status = 'submitted'`).
- **One Pitch Per Opportunity:** An artist can pitch to a specific brief only once (`UNIQUE(brief_id, artist_id)`).

### 6.3 Pitch Status Lifecycle & Mandatory Feedback

```
[ Saved Draft ]
      │
      ▼
[ Submitted ] ──► [ Under Review ] ──► [ Shortlisted ] ──► [ Accepted ]
      │
      └──► [ Declined ] (Mandatory Feedback Required)
```

- **Pitch Statuses:** `submitted`, `under_review`, `shortlisted`, `saved`, `accepted`, `declined`.
- **Mandatory Decline Feedback:** When a curator or gallery declines a pitch (`status = 'declined'`), the reviewer **must provide constructive feedback** in `declineFeedback`.

---

## 7. DIRECT REQUESTS, STUDIO VISITS & COMMUNICATIONS

### 7.1 The Four Request Types
When an eligible role initiates contact via `POST /api/requests`:
1. `pvr`: Access request to view private, unreleased portfolio artworks.
2. `visit`: Studio or gallery visit request. Requester specifies `requestedDate`, `requestedTime`, `location`, and `purpose`.
3. `introduction`: Formal introduction request (e.g. collector requesting curator/advisor liaison).
4. `enquiry`: Artwork acquisition, provenance, or exhibition inquiry.

### 7.2 Strict Decline Feedback Rule
If a recipient declines any request (`status = 'declined'` via `PATCH /api/requests/:id/respond`), the backend strictly enforces:
- `declineFeedback` is mandatory.
- Minimum length of **5 characters**.
- Failing to provide feedback returns `400 Bad Request`: `"Mandatory decline feedback (minimum 5 characters) is required when declining any request."`

### 7.3 Studio Visit Lifecycle
1. Requester submits visit request with proposed date/time.
2. Recipient accepts request and schedules or confirms via `PATCH /api/requests/:id/visit/schedule` (`confirmedDate`, `confirmedTime`, `location`, `notes`).
3. Visit status progresses: `pending` -> `accepted` / `scheduled` -> `completed` (or `cancelled` / `declined`).
4. **Auto-Completion:** When the scheduled date passes, the backend automatically transitions the visit request to `completed`.

### 7.4 Private Messaging Threads
- **Gated Access:** Users cannot message each other arbitrarily.
- **Thread Spawning:** A private thread is spawned automatically only when an interaction Request is formally accepted.
- **Participant Integrity:** Both sender and recipient are registered as `ThreadParticipant`. Any attempt by an outside user to view or post into the thread returns `403 Forbidden`.
- **Endpoint:**
  - List conversations: `GET /api/threads`
  - Read thread messages: `GET /api/threads/:id`
  - Send message: `POST /api/threads/:id/messages` with `{ "body": "..." }`

---

## 8. PRIVACY, DATA MASKING & CONTACT REVEALS

High-value transactions and elite artistic reputations require enterprise privacy safeguards:

### 8.1 Contact Information Masking
The `User` model stores up to two primary emails (`email1`, `email2`) and two phone numbers (`phone1`, `phone2`).
When viewed via `GET /api/users/:id/contact`:
- **Unmasked Viewing:** Only returned unmasked if:
  1. The viewer is the user themselves (`viewerId === targetUserId`).
  2. The viewer is an `admin`.
  3. An interaction request between the two parties has been formally **accepted**.
  4. An audited contact reveal record exists in `contact_reveals`.
- **Masked Format:**
  - Email: `j***e@domain.com` (first and last char of handle visible).
  - Phone: `+91******10` (country code and last 2 digits visible).

### 8.2 Audited Contact Reveals (`POST /api/users/:id/reveal-contact`)
- Any explicit contact reveal creates an immutable audit row in `contact_reveals` with `revealerId`, `targetId`, and timestamp.
- **Collector Protection Exception:** A viewer **cannot force a contact reveal on a Collector**. If the target user is a collector, contact details remain private unless the collector initiated an interaction that was subsequently accepted.

---

## 9. SOCIAL GRAPH: FOLLOWS, SHORTLISTS & MOODBOARDS

### 9.1 Follows
- Any verified user (Collector, Gallery, Art Professional, Artist) can follow an Artist (`POST /api/follows/:artistId`).
- Self-following is blocked.
- Following triggers an in-app notification to the artist.
- Unfollow is available via `DELETE /api/follows/:artistId`.

### 9.2 Art Professional Shortlists (`/api/shortlists`)
- Curators and art advisors can create named, themed shortlists (e.g. *"Venice Biennale Candidates 2027"*, *"Emerging Ceramicists"*).
- **Security Check:** Database trigger `trg_shortlist_owner_role` strictly prevents any user whose role is not `art_professional` from creating a shortlist.

### 9.3 Collector Collections & Moodboards (`/api/collectors/me/collections`)
- Private collectors can assemble thematic collections (moodboards) by adding portfolio items (`portfolioItemId`) with private notes.
- Private collections are restricted to the owner collector.

---

## 10. OBJECT STORAGE & ASSET MANAGEMENT

THE PLINTH IQ utilizes high-performance object storage (Cloudflare R2 / AWS S3) with local storage fallback:

### 10.1 Direct Pre-Signed Upload Workflow (Recommended)
1. Browser requests pre-signed URL: `POST /api/storage/presigned-url` with `{ "filename": "artwork1.jpg", "mimeType": "image/jpeg", "folder": "artworks", "size": 4200000 }`.
2. Backend validates size and MIME type, creates an `UploadedAsset` record with status `'pending'`, and returns a secure pre-signed PUT URL.
3. Client uploads binary payload directly to Cloudflare R2 via HTTP PUT.
4. Client confirms upload completion: `POST /api/storage/confirm-upload` with `{ "key": "<storage-key>" }`.
5. Backend updates asset status to `'uploaded'`.

### 10.2 Server Upload Fallback
- Direct multipart form-data upload via `POST /api/storage/upload?folder=artworks` (50MB maximum file size).

---

## 11. NOTIFICATIONS & EMAIL SYSTEM

Dual-channel notification architecture ensures members never miss high-value opportunities:
1. **In-App Notification Center:** Persisted in `notifications` table, partitioned by user, category (`system`, `opportunities`, `requests`, `profile`), unread badge tracking, mark-as-read, and soft-deletion.
2. **Transactional Emails:** Dispatched via Nodemailer SMTP in branded, responsive HTML templates.
   - **Supported Notification Categories:**
     `AUTH`, `ONBOARDING`, `VERIFICATION`, `PITCH_SUBMISSION`, `PITCH_STATUS_UPDATE`, `PVR_REQUEST`, `PVR_STATUS_UPDATE`, `PRIVATE_VIEWING`, `BRIEF_OPPORTUNITY`, `DIRECT_INQUIRY`, `CONTACT_REVEAL`, `CONVERSATION_MESSAGE`, `SYSTEM`.

---

## 12. COMPLETE API ENDPOINT CATALOG

Base URL: `http://localhost:3001/api` (Development) / `https://plinth.demotempwebsite.co.in/api` (Production)

### 12.1 Authentication (`/auth`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/auth/signup` | Public | Registers user with status `pending_verification`. |
| `POST` | `/auth/verify-email` | Public | Submits verification token to verify email. |
| `GET` | `/auth/verify-email?token=...` | Public | Browser link verification for email token. |
| `POST` | `/auth/resend-verification` | Public | Resends email verification link. |
| `POST` | `/auth/login` | Public | Authenticates credentials. Checks verification & active status. |
| `POST` | `/auth/forgot-password` | Public | Generates password reset token and sends email. |
| `POST` | `/auth/reset-password` | Public | Resets password using verification token. |
| `GET` | `/auth/me` | Authenticated | Fetches profile and settings of logged-in user. |
| `PATCH`| `/auth/change-password` | Authenticated | Changes password with current password check. |
| `GET` | `/auth/settings` | Authenticated | Retrieves user notification & UI settings. |
| `PATCH`| `/auth/settings` | Authenticated | Updates user notification & UI settings. |
| `POST` | `/auth/delete-account` | Authenticated | Deactivates account with password verification. |

### 12.2 Onboarding (`/onboarding`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/onboarding/artist` | Authenticated (Artist) | Submits full artist profile, mediums, aesthetics, CV, portfolio. |
| `POST` | `/onboarding/gallery` | Authenticated (Gallery) | Submits gallery details, spaces, locations, roster. |
| `POST` | `/onboarding/art-professional` | Authenticated (Art Prof) | Submits curator/advisor profile, preferences, credentials. |
| `POST` | `/onboarding/collector` | Authenticated (Collector) | Submits collector profile; automatically activates account. |
| `GET` | `/onboarding/status` | Authenticated | Checks onboarding completion state. |

### 12.3 Identity Verification (`/verification`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/verification/submit` | Authenticated | User submits proof/evidence links for KYC review. |
| `POST` | `/verification/support` | Authenticated | Submits verification inquiry to curation support team. |
| `GET` | `/verification/status` | Authenticated | Returns current user verification decision and latest submission. |
| `GET` | `/verification/queue` | Admin Only | Lists queue of pending, verified, or rejected submissions. |
| `GET` | `/verification/:id` | Admin Only | Retrieves full evidence dossier for a specific submission. |
| `PATCH`| `/verification/:id/decision`| Admin Only | Approves (`verified`) or rejects submission with reviewer notes. |

### 12.4 Artists (`/artists`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/artists` | Public | Discovery search with taxonomy, career stage, location filters. |
| `GET` | `/artists/me` | Artist Only | Full editable profile for authenticated artist. |
| `PUT` | `/artists/me` | Artist Only | Upserts profile fields, biography, statement, contact info. |
| `GET` | `/artists/:id` | Public | Public profile (shows up to 10 public portfolio items). |
| `POST` | `/artists/me/aesthetics` | Artist Only | Adds an aesthetic term (max 10 enforced). |
| `DELETE`| `/artists/me/aesthetics/:id`| Artist Only | Removes an aesthetic association. |
| `POST` | `/artists/me/portfolio` | Artist Only | Adds an artwork item (max 10 public enforced). |
| `PATCH`| `/artists/me/portfolio/:id` | Artist Only | Updates artwork details, sort order, or public visibility. |
| `DELETE`| `/artists/me/portfolio/:id` | Artist Only | Deletes a portfolio artwork. |
| `PATCH`| `/artists/me/portfolio/reorder`| Artist Only | Updates display order of portfolio artworks. |
| `POST` | `/artists/me/cv` | Artist Only | Adds CV entry (exhibition, award, residency, education). |
| `PUT` | `/artists/me/cv/:id` | Artist Only | Updates an existing CV entry. |
| `DELETE`| `/artists/me/cv/:id` | Artist Only | Removes a CV entry. |
| `GET` | `/artists/:id/pvr` | Authenticated | Fetches private PVR artworks (requires active PVR grant). |

### 12.5 Galleries (`/galleries`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/galleries` | Public | Discovery search for galleries with space type & city filters. |
| `GET` | `/galleries/me` | Gallery Only | Full gallery profile for authenticated user. |
| `PUT` | `/galleries/me` | Gallery Only | Updates gallery details, ethos, director details. |
| `GET` | `/galleries/me/roster` | Gallery Only | Lists represented artists on gallery roster. |
| `POST` | `/galleries/me/roster` | Gallery Only | Adds an artist to the gallery roster. |
| `DELETE`| `/galleries/me/roster/:artistId`| Gallery Only | Removes artist from gallery roster. |
| `PATCH`| `/galleries/me/roster/:artistId/status`| Gallery Only | Updates roster artist status (`active`, `pending`, `inactive`). |
| `GET` | `/galleries/me/exhibitions` | Gallery Only | Lists exhibitions hosted by gallery. |
| `POST` | `/galleries/me/exhibitions` | Gallery Only | Creates new exhibition entry with dates and artist line-up. |
| `PUT` | `/galleries/me/exhibitions/:id` | Gallery Only | Updates exhibition details. |
| `DELETE`| `/galleries/me/exhibitions/:id` | Gallery Only | Deletes exhibition entry. |
| `GET` | `/galleries/:id` | Public | Public gallery profile and exhibition listing. |

### 12.6 Art Professionals (`/art-professionals`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/art-professionals` | Public | Discovery directory of curators and art advisors. |
| `GET` | `/art-professionals/me` | Art Prof Only | Full authenticated profile. |
| `PUT` | `/art-professionals/me` | Art Prof Only | Updates professional biography, organization, and focus. |
| `GET` | `/art-professionals/me/preferences`| Art Prof Only | Retrieves medium/scale/career preferences. |
| `PUT` | `/art-professionals/me/preferences`| Art Prof Only | Updates opportunity preferences. |
| `GET` | `/art-professionals/:id` | Public | Public curator/advisor profile. |

### 12.7 Collectors (`/collectors`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/collectors` | Public | Pseudonym-safe collector directory. |
| `GET` | `/collectors/me` | Collector Only | Full profile for authenticated collector. |
| `PUT` | `/collectors/me` | Collector Only | Updates handle, bio, privacy settings, collecting intent. |
| `GET` | `/collectors/me/collections` | Collector Only | Lists private moodboards / artwork collections. |
| `POST` | `/collectors/me/collections` | Collector Only | Creates a new private moodboard collection. |
| `GET` | `/collectors/me/collections/:id`| Collector Only | Fetches specific collection and saved artworks. |
| `PUT` | `/collectors/me/collections/:id`| Collector Only | Updates collection title/description. |
| `DELETE`| `/collectors/me/collections/:id`| Collector Only | Deletes a private collection. |
| `POST` | `/collectors/me/collections/:id/items`| Collector Only | Adds an artwork to a collection with private note. |
| `DELETE`| `/collectors/me/collections/:id/items/:itemId`| Collector Only| Removes an artwork from a collection. |
| `GET` | `/collectors/:id` | Public | Public profile (pseudonymised unless authorized). |

### 12.8 Opportunities & Pitches (`/opportunities`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/opportunities` | Public | Search published briefs (`gallery_open_call`, `curatorial_brief`, `patronage_brief`). |
| `GET` | `/opportunities/mine` | Authenticated | Lists briefs posted by authenticated user. |
| `GET` | `/opportunities/my-pitches` | Artist Only | Lists all pitches submitted by logged-in artist. |
| `GET` | `/opportunities/pitches/received`| Brief Owner | Unified list of all pitches received across all user's briefs. |
| `GET` | `/opportunities/pitches/:pitchId`| Brief Owner / Artist | Fetches single pitch detail dossier. |
| `GET` | `/opportunities/:id` | Public | Full brief detail including deadlines and guidelines. |
| `POST` | `/opportunities` | Gallery / Curator / Collector | Creates brief (role-scoped). |
| `PUT` | `/opportunities/:id` | Brief Owner | Updates brief details. |
| `DELETE`| `/opportunities/:id` | Brief Owner | Deletes brief. |
| `GET` | `/opportunities/:id/pitches` | Brief Owner | Fetches received pitches for a specific brief. |
| `POST` | `/opportunities/:id/pitch` | Artist Only | Submits pitch (consumes monthly allowance unless draft). |
| `PATCH`| `/opportunities/pitches/:pitchId/status`| Brief Owner | Transitions pitch status (`shortlisted`, `accepted`, `declined`). |
| `POST` | `/opportunities/pitches/:pitchId/withdraw`| Artist Only | Withdraws submitted pitch. |
| `PATCH`| `/opportunities/pitches/:pitchId/notes` | Brief Owner | Updates private curator notes on a pitch. |

### 12.9 Requests & PVR (`/requests`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/requests` | Authenticated | Initiates a Request (`pvr`, `introduction`, `visit`, `enquiry`). Enforces policy matrix. |
| `GET` | `/requests/sent` | Authenticated | Lists all requests sent by current user. |
| `GET` | `/requests/received` | Authenticated | Lists all requests received by current user. |
| `GET` | `/requests/activity` | Authenticated | Chronological unified feed of interactions. |
| `GET` | `/requests/pvr/session/:sessionId`| Authenticated | Resolves dynamic PVR room session. |
| `GET` | `/requests/:id` | Request Participant | Views request status and full history. |
| `PATCH`| `/requests/:id/respond` | Request Recipient | Accepts or declines request. Mandatory feedback on decline! |
| `PATCH`| `/requests/:id/withdraw` | Request Sender | Withdraws pending request. |
| `PATCH`| `/requests/:id/complete` | Request Participant | Marks visit as completed. |
| `PATCH`| `/requests/:id/visit/schedule`| Request Participant | Confirms date, time, location for studio visit. |
| `POST` | `/requests/:id/pvr/artworks`| Artist Only | Updates granted artworks for a PVR session. |
| `POST` | `/requests/:id/pvr/documents`| Artist Only | Shares condition report or document into PVR. |
| `PATCH`| `/requests/:id/pvr/notes` | Artist Only | Saves private session notes on PVR. |
| `PATCH`| `/requests/:id/pvr/status` | Artist Only | Toggles PVR active session state (End/Resume). |

### 12.10 Private Threads & Messaging (`/threads`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/threads` | Authenticated | Lists all active conversation threads for current user. |
| `GET` | `/threads/:id` | Thread Participant | Retrieves chronological conversation message history. |
| `POST` | `/threads/:id/messages`| Thread Participant | Sends message into thread. Dispatches notifications. |

### 12.11 Social Graph (`/follows`, `/shortlists`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/follows/:artistId` | Authenticated | Follows an artist. |
| `DELETE`| `/follows/:artistId` | Authenticated | Unfollows an artist. |
| `GET` | `/follows` | Authenticated | Lists artists followed by current user. |
| `GET` | `/follows/check/:artistId`| Authenticated | Checks if user is currently following an artist. |
| `GET` | `/shortlists` | Art Prof Only | Lists shortlists owned by curator/advisor. |
| `POST` | `/shortlists` | Art Prof Only | Creates new curated shortlist. |
| `GET` | `/shortlists/:id` | Shortlist Owner | Retrieves shortlist details and saved artists. |
| `DELETE`| `/shortlists/:id` | Shortlist Owner | Deletes shortlist. |
| `POST` | `/shortlists/:id/artists` | Shortlist Owner | Adds artist to shortlist. |
| `DELETE`| `/shortlists/:id/artists/:artistId`| Shortlist Owner | Removes artist from shortlist. |

### 12.12 Contact & Privacy (`/users`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/users/:id/contact` | Authenticated | Returns contact emails and phones (masked unless authorized). |
| `POST` | `/users/:id/reveal-contact`| Authenticated | Reveals contact info and records immutable audit log. |

### 12.13 Storage & Assets (`/storage`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `POST` | `/storage/presigned-url` | Authenticated | Generates pre-signed Cloudflare R2 PUT URL. |
| `POST` | `/storage/confirm-upload` | Authenticated | Confirms upload to mark asset `'uploaded'`. |
| `GET` | `/storage/assets` | Authenticated | Lists user's tracked uploaded files. |
| `POST` | `/storage/upload` | Authenticated | Fallback multipart file upload (max 50MB). |

### 12.14 Notifications (`/notifications`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/notifications` | Authenticated | Lists user notifications. |
| `GET` | `/notifications/unread-count`| Authenticated | Returns unread badge count. |
| `PATCH`| `/notifications/read-all`| Authenticated | Marks all notifications as read. |
| `PATCH`| `/notifications/:id/read`| Authenticated | Marks individual notification as read. |
| `DELETE`| `/notifications/:id` | Authenticated | Soft-deletes notification. |

### 12.15 Admin Governance (`/admin`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/admin/kpis` | Admin Only | Platform-wide membership, briefs, pitch conversion KPIs. |
| `GET` | `/admin/requests-kpis` | Admin Only | 30-day interaction and conversion analytics. |
| `GET` | `/admin/users` | Admin Only | Searches and filters user directory. |
| `GET` | `/admin/users/:id` | Admin Only | Comprehensive profile, activity, and audit overview. |
| `PATCH`| `/admin/users/:id/status`| Admin Only | Activates, deactivates, or suspends user. |
| `GET` | `/admin/briefs` | Admin Only | Reviews all briefs across platform. |
| `PATCH`| `/admin/briefs/:id/status`| Admin Only | Closes, unpublishes, or reopens brief. |
| `GET` | `/admin/pitches` | Admin Only | Monitors pitches submitted across all briefs. |
| `GET` | `/admin/requests` | Admin Only | Audits all interaction requests. |
| `GET` | `/admin/permissions` | Admin Only | Retrieves Interaction Permission Matrix rules. |
| `PUT` | `/admin/permissions` | Admin Only | Modifies interaction mode for a role pair. |
| `GET` | `/admin/activity` | Admin Only | System audit activity log. |

### 12.16 Shared Taxonomy (`/taxonomy`)
| Method | Endpoint | Access | Summary |
| :--- | :--- | :--- | :--- |
| `GET` | `/taxonomy?category=medium\|aesthetic\|interest` | Public | Lists curated taxonomy terms. |

---

## 13. CHATBOT RAG FAQ & SCENARIOS DIRECTORY

The following question-and-answer pairs reflect common edge cases, errors, and workflows to assist chatbot agents in responding accurately to user inquiries.

### Q1: Why can't I directly message a Collector or Gallery as an Artist?
**Answer:** THE PLINTH IQ enforces an anti-spam Interaction Permission Matrix. Direct outreach from an `artist` to a `collector` is strictly blocked (`mode: 'blocked'`), and outreach to a `gallery` is limited to pitching published opportunities (`mode: 'pitch_only'`). To connect with a gallery, explore active Open Calls under Opportunities and submit a structured pitch. Collectors initiate contact when they discover an artist's public portfolio or shortlist recommendations.

### Q2: What is the monthly pitch limit and how does it reset?
**Answer:** Every artist is allocated **3 official pitches per calendar month**. This limit is strictly enforced at the database level. Unused allowances do not roll over to subsequent months. The allowance automatically resets on the first day of each calendar month. Saving a draft pitch (`status = 'saved'`) does not consume your monthly quota; the quota is consumed only upon official submission (`status = 'submitted'`).

### Q3: Why is my public portfolio limited to 10 artworks?
**Answer:** THE PLINTH IQ emphasizes curatorial restraint and portfolio quality. A database trigger (`trg_portfolio_public_limit`) limits public items to 10. To showcase additional, reserved, or high-value works, set `isPublic = false` on those artworks. These private works will remain hidden until you grant access via an accepted Private Viewing Room (PVR) session.

### Q4: How does a Private Viewing Room (PVR) session work?
**Answer:** A prospective buyer, curator, or gallery submits a PVR request. Once you accept the request, a secure PVR session is activated, a private direct messaging thread is automatically created, and you can selectively grant viewing rights to specific private works or share condition reports and authenticity documentation. You can pause, resume, or conclude the session at any time.

### Q5: Why are phone numbers and email addresses masked on profiles?
**Answer:** All personal contact details (email and phone) are masked by default (e.g. `j***e@domain.com`, `+91******10`) to protect member privacy and prevent offline solicitation. Contact details are automatically unmasked once an interaction request between both parties has been formally accepted, or when a user performs an audited contact reveal. Note: Collector contact details cannot be revealed unless the collector initiates an interaction that is accepted.

### Q6: Why did declining a request fail with a 400 Bad Request?
**Answer:** When declining any request or pitch on THE PLINTH IQ, providing constructive feedback (`declineFeedback`) of **at least 5 characters** is strictly mandatory. The platform enforces this rule to maintain professional, respectful, and constructive engagement within the community.

### Q7: Can a Collector publish an open call for an art exhibition?
**Answer:** No. Collectors may only publish non-commercial `patronage_brief` opportunities, specifically restricted to: `Residency Space`, `Public Installation Funding`, or `Private Pop-Up Exhibition`. Commercial exhibition open calls can only be published by verified `gallery` accounts, and curatorial briefs can only be published by `art_professional` accounts.

### Q8: How long does identity verification take after onboarding?
**Answer:** For Artists, Galleries, and Art Professionals, submitted evidence is placed into the curation committee review queue (`pending`). Reviews are typically completed within 24 to 48 business hours. Collectors are activated immediately upon completing onboarding and do not require manual verification queue approval.

### Q9: Who can create curated Shortlists?
**Answer:** Curated Shortlists are exclusively available to **Art Professionals** (Curators and Art Advisors). This is enforced by database trigger `trg_shortlist_owner_role`. Collectors have their own counterpart feature called **Collections** (private moodboards).

### Q10: How do I withdraw a pitch I already submitted?
**Answer:** An artist can withdraw their pitch by navigating to the pitch detail view or calling `POST /api/opportunities/pitches/:pitchId/withdraw`. Note that withdrawing an officially submitted pitch does not refund the consumed monthly pitch quota.

---

## 14. DATA MODEL CHEAT SHEET & PRISMA ENUMS

```prisma
enum UserRole {
  artist
  gallery
  art_professional
  collector
  admin
}

enum AccountStatus {
  active
  inactive
  pending_verification
}

enum VerificationStatus {
  unverified
  pending
  verified
  rejected
}

enum CareerStage {
  emerging
  mid_career
  established
}

enum ScaleRange {
  small
  medium
  large
}

enum TaxonomyCategory {
  medium
  aesthetic
  interest
}

enum SpaceType {
  digital
  commercial_brick_mortar
  hybrid_pop_up
  non_profit_project_space
  artist_run_space
}

enum BriefType {
  gallery_open_call
  curatorial_brief
  patronage_brief
}

enum BriefStatus {
  draft
  published
  closed
}

enum PitchStatus {
  submitted
  shortlisted
  under_review
  saved
  accepted
  declined
}

enum RequestType {
  pvr
  introduction
  visit
  enquiry
}

enum RequestStatus {
  pending
  accepted
  declined
}

enum VisitStatus {
  pending
  accepted
  declined
  scheduled
  completed
  cancelled
}
```

---

*THE PLINTH IQ — Curato Matrix Engineering & Curation Governance Team*
