# CAMLEAP and ONEFOP: brand usage

**Status:** normative. Decided by the owner on 2026-10-12; one white CAMLEAP masthead everywhere since 2026-11-25 (it replaced the navy official band of 2026-11-11).
**Scope:** every surface of `react-web/` and the emails it sends. Official PDF exports are out of scope (see §Official documents).

---

## The relationship

ONEFOP (Observatoire national de l'emploi et de la formation professionnelle, under MINEFOP) owns the platform. CAMLEAP is the platform.

**CAMLEAP is the product; ONEFOP endorses it.** People do their work in CAMLEAP; the State speaks as ONEFOP.

## The name

The platform's name is written **CAMLEAP**, one word, in capitals, exactly as on the logo. Not CAM-LEAP, not CamLEAP, not Camleap.

This applies to the interface, the browser tab, emails and user-facing documentation. Code identifiers, file names and the repository may keep their existing spellings.

The full name is **Cameroon Labour and Employment Analytical Platform**, in French « Plateforme camerounaise d'analyse de l'emploi et du travail » (`site.platformName`). It is shown with the wordmark in every masthead and in the public footer (owner, 2026-11-25): beside it in the white masthead below (under it where there is no room), under it on the public site and in the footer.

## The rule

> CAMLEAP where people do the work, ONEFOP where the State speaks, both together only at the front door.

| Context | Mark | How |
|---|---|---|
| **Front door**: the public site | **Both, as one lockup** | ONEFOP emblem, a thin rule, the CAMLEAP wordmark and its full name (§The public site's header). |
| **Sign-in family**: sign-in, password, e-mail, agent sign-up | **CAMLEAP alone** | The white masthead (below); « Une plateforme de l'ONEFOP » at the foot of the page. |
| **Registration wizard** | **CAMLEAP alone** | As the sign-in family. The wordmark asks before leaving a part-filled form. |
| **Working screens**: questionnaire header, respondent home | **CAMLEAP only** | The wordmark and its full name, top left. The respondent home has the white masthead; the questionnaire has the same mark, smaller, in its own header, without the full name below 600px, where the pinned header needs the room. |
| **Official and legal moments**: the questionnaire start notice, submission receipt, emails | **ONEFOP leads** | The ONEFOP emblem heads the notice as the issuing authority. CAMLEAP appears only as the opening beat or as "transmitted via CAMLEAP". |
| **Staff console** | **CAMLEAP in the bar** (owner, 2026-11-25) | One white bar: the wordmark, its full name and « Console des agents », over the hairline with its short tricolour. The rail is the official navy and carries no logo. No coat of arms. |
| **Browser tab, favicon** | **CAMLEAP** | Tab title "CAMLEAP". The favicon is a square CAMLEAP mark. |

### The white masthead (owner, 2026-11-25)

One masthead heads the sign-in family, the registration wizard and the respondent home (`AppMasthead.tsx`; the owner's registration design of 2026-11-25): on white, the CAMLEAP wordmark in its own colours at the far left, a thin rule and its full name beside it on two lines (under it, without the rule, on a phone), the other language on the right, and underneath a hairline that opens with a short tricolour, 120px in three equal thirds. It is 78px tall, 89px on a phone, and pinned from 900px on the respondent home only, over the rail. The staff console and the questionnaire carry the same mark, smaller (`CamleapMark.tsx`, compact), in their own bars, with the name under the wordmark below 1360px, and the same foot (`MastheadRibbon.tsx`), its hairline the whole width. The tricolour line once pinned to the top of the console window is gone. No ONEFOP emblem and no coat of arms there: ONEFOP is named in words at the foot of the sign-in family. It replaced the navy band with the Republic, the emblem and the ministry (option D, 2026-11-11). Teal `--cam-primary` stays the only action colour; the navy is identity, never a button.

### The public site's header (owner, 2026-11-25)

The public site (home, programme, help) has one simple header: a white row with, on the left, the front-door lockup (the ONEFOP emblem at 66px, 60px on a phone, a thin rule, the CAMLEAP wordmark in the official navy and, on two lines under it, its full name) and, on the right, the three tabs (the current one teal and underlined), the other language as a text link and « Connexion » as a navy outlined button; the flag tricolour runs under the row in three equal thirds. It is sticky from 641px; below that it takes two rows (lockup; then « Connexion », language and Menu) and scrolls away. The footer keeps the emblem and the CAMLEAP logo in its own colours, each on its white plate.

**Never:**

- both logos side by side in a working screen's header — two marks competing for attention;
- the ONEFOP emblem as decoration on screens where ONEFOP is not speaking;
- the CAMLEAP logo on a background it does not read on (the navy "LEAP" disappears on dark: use the reversed logo);
- a recoloured, stretched, outlined or shadowed logo.

## Official documents

Official PDF exports (questionnaire copies, receipts generated by the backend) carry the ONEFOP / MINEFOP letterhead of the paper forms only. Changing them is an official-output change and needs explicit human approval (CLAUDE.md §21).

## Assets

| File | Use |
|---|---|
| `react-web/public/images/onefop_logo.png` | ONEFOP emblem (218×214, transparent). |
| `react-web/public/images/cameroon-coat-of-arms.svg` | Coat of arms of the Republic of Cameroon, vector (600×680), supplied by the owner 2026-11-08. **Not used since 2026-11-11** (option D: the ONEFOP emblem heads every band). Kept for an official document that may need it; if it is ever used again: never below 40px, never recoloured or cropped. |
| `react-web/public/images/armoiries_cameroon.png`, `cameroon_seal_cropped.png` | **Do not use.** A blurred 360px copy and a watermarked stock preview (dreamstime ID 114588331, not licensed). Candidates for deletion. |
| `react-web/public/images/camleap-logo.svg` | CAMLEAP wordmark, vector, for light backgrounds. Its viewBox is the artwork's ink box (270.29×38.13), so the mark fills whatever box it is given and needs no padding allowance. Every working screen and the front-door lockup use this. |
| `react-web/src/components/brand/CamleapOvalMark.tsx` | The launch mark: the same wordmark inside an oval frame, inline SVG. One use only — the beat the questionnaire's start page opens on, where the frame traces itself and the name rises inside it. Inline because an `<img>` cannot be animated. |
| `react-web/public/images/camleap_logo.png` | The former raster logo (858×143, transparent). Superseded in react-web on 2026-10-12 by the SVG above; still the Flutter client's asset (`assets/images/camleap_logo.png`). |
| `react-web/public/images/camleap-logo-navy.svg` | The wordmark in one colour, the official navy (owner, 2026-11-25: the public site's header shows CAMLEAP in a single colour). Same paths as `camleap-logo.svg`. On navy grounds the logo is not recoloured: it sits on a white plate in its own colours (the footer). |
| `react-web/src/app/icon.svg` | The square CAMLEAP mark (2026-10-20): the wordmark's leaping A — navy, with its two leaf accents — on a white plate, paths copied from `camleap-logo.svg`. Rendered from it: `favicon.ico` (16/32/48), `apple-icon.png` (180). Browser tab, home-screen icon. |
| `react-web/src/app/opengraph-image.png` | The link preview (1200×630) for every page: the wordmark and « ONEFOP · MINEFOP » on white. What a chat app or social site shows when a CAMLEAP link is shared. |
| *(to make)* simplified ONEFOP mark | Anywhere the emblem must appear below 56px. A reduced form of the seal that survives 24–32px, as state seals usually have. Until it exists, those surfaces name ONEFOP in words instead. |

## Logo colours

The artwork's four inks are `--cam-logo-green` `#077440`, `--cam-logo-navy` `#021f40` and the two leaf accents `--cam-logo-accent` `#0e8445` and `--cam-logo-accent-light` `#58ad3b` (tokens.css). They are the logo's own colours and nothing else uses them: the UI colour is the brand teal `--cam-primary` `#00766c` (hover `--cam-primary-dark` `#004d40`), on the signed-in app and the public portal alike; the portal's `--cam-portal-mint*` and `--cam-portal-teal-dark` tokens are aliases of it, not a palette of their own (2026-10-21). The inline launch mark paints itself from these tokens; the static `.svg` carries the same values literally, since an `<img>` is never reached by the stylesheet.

The 2026-10-12 vector artwork shifted both inks slightly from the raster logo it replaced: navy `#001a3c` → `#021f40`, green `#006e3a` → `#077440`.

## Minimum sizes

The CAMLEAP logo is not shown below 16px tall. The vector wordmark is 7.09 times as wide as it is tall, so that floor is a width of 114px — which is what the one-line auth header sets (`.cam-brand-lockup--compact`, raised from 96px on 2026-10-12, where it had been drawing the mark 13.5px high). Leave clear space around each mark of at least half its height.

**The ONEFOP emblem is not shown below 56px** (`--cam-brand-emblem-min`, decided by the owner on 2026-10-12; this section said 24px until then). It is a seal, not a logo: ring lettering around a magnifier and a globe. Below 56px the lettering is an illegible smear, and a crisp CAMLEAP wordmark beside a smudge reads as amateur — the opposite of what an endorsement is for. It was being shown at 48px in the registration rail and 32px in the one-line auth header.

**Where there is not room for 56px, the endorsement is carried by the words, not the emblem.** "Une plateforme de l'ONEFOP" at 12px is legible; the seal at 32px is not. The one-line auth header (`AuthHeader`, `.cam-brand-lockup--compact`) does exactly this: the CAMLEAP logo, then ONEFOP in words, and no emblem.

This floor is why the Assets table below asks for a simplified ONEFOP mark. Until one exists, no surface may show the seal small — it drops the emblem instead.
