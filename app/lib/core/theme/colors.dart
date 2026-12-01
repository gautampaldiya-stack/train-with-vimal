import 'package:flutter/painting.dart';

/// Every colour in the app. Values come from design/screens/twv.css (:root) and docs/design.md §1.1.
/// Widgets never use a hex value directly — always one of these.
abstract final class AppColors {
  static const bg = Color(0xFFF5F5F5);
  static const panel = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const sub = Color(0xFFF1F1EE);
  static const hover = Color(0xFFEEF3FE);
  static const line = Color(0xFFE6E6E1);
  static const line2 = Color(0xFFD4D4CE);
  static const lineHover = Color(0xFFBDBDB6);
  static const text = Color(0xFF171717);
  static const text2 = Color(0xFF3F3F46);
  static const muted = Color(0xFF6B6B70);
  static const accent = Color(0xFF2563EB);
  static const accentHover = Color(0xFF1D4ED8);
  static const accentSoft = Color(0xFFEAF0FE);
  static const accentText = Color(0xFF1D4ED8);
  static const linkHover = Color(0xFF1E3A8A); // `a:hover` on the boards
  static const accentRing = Color(0xFFBFD3FB);
  static const white = Color(0xFFFFFFFF);
  /// Loading placeholders (core/widgets/skeleton.dart): the shape and the light that runs over it.
  static const skelBase = Color(0xFFEDEDE9), skelHi = Color(0xFFE0E0DA);
  static const black = Color(0xFF000000);

  static const okBg = Color(0xFFE8F6EE), okText = Color(0xFF11663D), okSolid = Color(0xFF22C55E);
  static const warnBg = Color(0xFFFFF1E6), warnText = Color(0xFF9A3A10);
  static const badBg = Color(0xFFFDECEC), badText = Color(0xFFA4231B), badHoverBg = Color(0xFFF9DCDA);
  static const infoBg = Color(0xFFEAF0FE), infoText = Color(0xFF1D4ED8);

  static const red = Color(0xFFE5484D), redHover = Color(0xFFCE2C31);
  static const darkHover = Color(0xFF333333);
  static const outlineHover = Color(0xFFF6F6F3);
  static const tableHead = Color(0xFFFBFBF9);
  static const tableHeadDt = Color(0xFFF7F7F5); // `.tbl.dt th` (My clients, Clients): uppercase head with a top line
  static const navActive = Color(0xFFFAFAFA);

  // Client app
  static const caBg = Color(0xFFF5F5F3);
  static const caWebBg = Color(0xFFFAFAF8);
  static const caAvBg = Color(0xFFE0E7FF), caAvText = Color(0xFF3730A3);
  static const grab = Color(0xFFD9D9D4);

  // Login / setup boards (wl-*)
  static const amberBg = Color(0xFFFFF4DB), amberText = Color(0xFFA15C00), amberSolid = Color(0xFFF59E0B);
  static const amberLine = Color(0xFFF6D99B), amberDeep = Color(0xFF8A5300); // off-plan chip on
  static const sky = Color(0xFF4FB8EE), skyMid = Color(0xFF2F8FE6), skySoft = Color(0xFFE3F3FD), skyFade = Color(0xFFF7FBFE);
  static const brandSoft = Color(0xFFEEF3FD); // web login side panel
  static const brandPanel = Color(0xFFD8E4FC); // web login side panel middle; its edges fade into caWebBg
  static const purpleBg = Color(0xFFF1ECFE), purpleText = Color(0xFF6D28D9); // ch-ic purple
  static const dotOff = Color(0xFFCBD5E1); // intro slide dots
  static const shadowSoft = Color(0x0A171717), shadowBlue = Color(0x142563EB); // intro picture card
  static const pickBg = Color(0xFFF7FAFF); // selected goal / diet / option card
  static const segTrack = Color(0xFFE4E4DF); // setup progress segments
  static const dayOff = Color(0xFFE8E8E4);
  static const vegGreen = Color(0xFF16A34A), eggAmber = Color(0xFFD97706), meatRed = Color(0xFFB91C1C);
  static const track = Color(0xFFECECE8);

  // Client Home (ch-*)
  static const tickRing = Color(0xFFCFCFC9); // empty tick / rest-day dashed ring
  static const daySubOn = Color(0xFFC9C9C9); // weekday letter on the black picked day
  static const barTrack = Color(0xFFEDEDE9);
  static const carbs = Color(0xFFD9A100), fat = Color(0xFFDB2777);
  static const warmBg = Color(0xFFFFF1EA), warm = Color(0xFFFF7A45); // water
  static const icAmberBg = Color(0xFFFFF4E0), icAmberText = Color(0xFF9A5B00);
  static const nextBg = Color(0xFFF7F7F4);
  static const sessText = Color(0xFF1E3A8A);
  static const heroGreen = [Color(0xFFEEF6EF), Color(0xFFF8FBF8)];
  // Home hero (ClientHomeHero board, Gautam picked it 2026-10-16): sky → blue gradient, white text on it.
  static const homeHero = [Color(0xFF4FB8EE), Color(0xFF2F8FE6), Color(0xFF2563EB)];
  static const homeHeroBtn = Color(0x33FFFFFF); // bell button (white 20%)
  static const homeHeroDotRing = Color(0xFF3A9DEA);
  static const homeHeroSub = Color(0xE6FFFFFF); // 90% white
  static const weekShadow = Color(0x14171717); // 0 6 18 / .08 under the week strip
  static const heroBlue = [Color(0xFFEAF1FE), Color(0xFFF7FAFF)];
  static const heroGray = [Color(0xFFF1F1EE), Color(0xFFFAFAF8)];
  static const chevron = Color(0xFFA1A19B);
  static const strike = Color(0xFFB5B5AF);
  static const avGreenBg = Color(0xFFDCFCE7), avGreenText = Color(0xFF166534);

  // Client Train / Workout logger (tn-*, cg-*, bm-*, cl-*, cr-*, cd-*)
  static const tnBlueBg = Color(0xFFEAF1FE);
  static const noteBg = Color(0xFFE7EEFC), noteLine = Color(0xFFCFDDFA); // coach note in the guide
  static const videoScrim = [Color(0x00000000), Color(0x8C000000)]; // under the video controls
  static const videoDark = [Color(0xFF1F2937), Color(0xFF3F4A5A)];
  static const bmOff = Color(0xFFDCDCD5), bmStrong = Color(0xFF7FA3F0), bmLight = Color(0xFFC9D8FA);
  static const metOff = Color(0xFFE5E5E0);
  static const valPh = Color(0xFFA3A39C), tickOff = Color(0xFFC9C9C3), pressed = Color(0xFFE6E6E0);
  static const doneValBg = Color(0xFFEEF9F2), doneValLine = Color(0xFFBFE8CF);
  // Workout logger (Strong-like, Probid 17 Nov): white page, grey fields, green done rows.
  static const logField = Color(0xFFEDEDED), logFieldHover = Color(0xFFE3E3E3), logDoneRow = Color(0xFFDDF4E4), logDoneTick = Color(0xFF2EB85C);
  static const restAmber = Color(0xFFF5B544);
  static const goneGray = Color(0xFF6B6B66), goneRing = Color(0xFFEDEDEA);

  // Toasts
  static const toastStaff = Color(0xFF1F1F1F), toastStaffSub = Color(0xFFB5B5B0), toastStaffAction = Color(0xFF93B4FF);
  static const toastInk = Color(0xFF0E0F0C);
  static const toastInfo = Color(0xFF7CC4FF), toastWarn = Color(0xFFFFD166), toastErr = Color(0xFFFF7A45);
  static const toastDel = Color(0xFF2A2C25), toastDelText = Color(0xFFF2F3EC);
  static const truncTip = Color(0xFF1F1F22);

  // Scrims
  // Habits & supplements board (`hk-*`)
  static const missDot = Color(0xFFF6D2CF); // missed day dot, legend
  static const missBar = Color(0xFFF2A7A3); // missed day bar
  static const partDay = Color(0xFFFDE7C7); // week strip: some habits missed
  static const soonBg = Color(0xFFFCFCFA); // habit that starts later
  static const missTickBg = Color(0xFFFFF5F4);
  static const streak = Color(0xFFC2410C);
  static const cellBg = Color(0xFFF7F7F4); // stat cells, notes
  static const offA = Color(0xFFF3F3F0), offB = Color(0xFFFAFAF8); // not started stripes
  static const futCell = Color(0xFFF5F5F2), futLine = Color(0xFFD6D6D0), futLegend = Color(0xFFC9C9C3);
  static const lowText = Color(0xFF8A4B00); // running low

  // Food board (`nv-*`)
  static const nvCarbs = Color(0xFF38BDF8), nvFat = Color(0xFFF97316); // macro bars on the Food page
  static const wkBar = Color(0xFFD7DEEA), wkToday = Color(0xFF93B4F5), wkHi = Color(0xFFFCD38A); // This week bars; wkToday is also the target line

  // Check-ins board (`ck-*`)
  static const replyBg = Color(0xFFF2F7F3); // coach reply under a row / in the sheet
  static const slotOn = [Color(0xFFE9F1EA), Color(0xFFD7E6DA)], slotOnLine = Color(0xFF9AD8AE); // photo slot filled
  static const figBg = [Color(0xFFE9EEF0), Color(0xFFD5DEE2)], figText = Color(0xFF6B7B83); // photo placeholder
  static const scrimModal = Color(0x5C171717); // rgba(23,23,23,.36)
  static const scrimDrawer = Color(0x4D171717); // .30
  static const scrimSheet = Color(0x61111111); // rgba(17,17,17,.38)
  // Progress board (`px-*`)
  static const pxTiles = [ // photo placeholders t1–t4: (from, to, figure)
    (Color(0xFFEEF3FE), Color(0xFFD9E4FC), Color(0xFF7B95D6)),
    (Color(0xFFEDF7F1), Color(0xFFD3EEDD), Color(0xFF5E9F78)),
    (Color(0xFFFFF6E8), Color(0xFFFBE3BE), Color(0xFFC08A3A)),
    (Color(0xFFF4F0FE), Color(0xFFE1D7FB), Color(0xFF8B72CF)),
  ];
  static const pxNone = Color(0xFFFAFAF8), pxNone2 = Color(0xFFF3F3F0), pxNoneFig = Color(0xFFC9C9C4); // "No photo" stripes
  static const pxBar = Color(0xFFA8C2F7), pxBarLo = Color(0xFFF5C46B), pxBarLoOn = Color(0xFFE39B12); // adherence bars
  static const pxHist = Color(0xFF93B4F8); // older measurement bars
  static const pxGoal = Color(0xFF16A34A); // goal line on the weight chart
  static const pxPoseBg = Color(0xE0FFFFFF); // pose label on a photo
  static const moAvBg = Color(0xFFFFE4D6), moAvText = Color(0xFF9A3412); // More: the client's own avatar
  static const lbPlayShadow = Color(0x29171717); // Library video play button (0 4 16 / .16)
  static const lbImgBg = Color(0xFFF3FAF5), lbImgLine = Color(0xFFCFE9D9); // Library image box (lb-img)
  static const moBan = Color(0xFFFFF8E6); // "Account deletion on …" banner (border amberLine, text amberDeep)
  static const moSwOff = Color(0xFFD9D9D4); // switch track off
  static const moBadBox = Color(0xFFFFFAFA), moBadLine = Color(0xFFF3C6C7); // Delete my account box
  // Trainer dashboard board (`td-*`)
  static const meAvBg = Color(0xFFDCE6FB); // `.profile .pav` top-right avatar (text accentText, hover ring accentSoft)
  static const tdNoteNew = Color(0xFFF3F7FF); // unread row in the bell dropdown
  static const tdOkIcon = Color(0xFF027A48); // "All check-ins reviewed" tick
  // `.tp-tl-ic` timeline dots by kind (Activity card): k-ci check-in, k-pl plan, k-cl client logs, k-ch session
  static const tlCiBg = Color(0xFFDBEAFE), tlCiFg = Color(0xFF1D4ED8);
  static const tlPlBg = Color(0xFFEDE9FE), tlPlFg = Color(0xFF6D28D9);
  static const tlClBg = Color(0xFFDCFCE7), tlClFg = Color(0xFF15803D);
  static const tlChBg = Color(0xFFFEF3C7), tlChFg = Color(0xFFB45309);
  static const viewerBg = Color(0xF0111111), viewerBtn = Color(0x29FFFFFF), viewerBtnHover = Color(0x47FFFFFF), viewerBtnDark = Color(0x8C111111); // full-size photo viewer

  /// Avatar pairs (bg, text), picked from the name so a person keeps their colour.
  static const avatars = [
    (Color(0xFFE0EAFF), Color(0xFF1E40AF)),
    (Color(0xFFE8F6EE), Color(0xFF11663D)),
    (Color(0xFFFFF1E6), Color(0xFF9A3A10)),
    (Color(0xFFF1EAFE), Color(0xFF5B21B6)),
    (Color(0xFFFDECF3), Color(0xFF9D174D)),
    (Color(0xFFE6F6F8), Color(0xFF0E6874)),
  ];

  /// Board avatar class `c1`–`c6` (the API sends it as `color` / `avatar_color`).
  static (Color, Color) avatarCode(String code) {
    final i = int.tryParse(code.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    return avatars[(i - 1).clamp(0, avatars.length - 1)];
  }

  // Client profile → Plans: `.media` exercise tiles t1–t4 (gradient from, to) and the icon on them.
  static const mediaTiles = [
    (Color(0xFFE8EDF7), Color(0xFFD3DCEC)),
    (Color(0xFFEEF0E8), Color(0xFFDADFCF)),
    (Color(0xFFF3ECE6), Color(0xFFE4D6CA)),
    (Color(0xFFECE9F4), Color(0xFFD8D2E8)),
  ];
  static const mediaFg = Color(0x47171717);
  static const changedLine = Color(0xFF9DB8F5), changedBg = Color(0xFFF6F9FF); // `.cp-ci.ch` changed for one client
  // Client profile → History (`.hg-*` plans chart, `.hs-*` journey) and Activity (`.tp-tl-ic.k-pk` plan rows).
  static const tlPkBg = Color(0xFFFCE7F3), tlPkFg = Color(0xFFBE185D);
  static const hgDone = Color(0xFFDCEBDF), hgOld = Color(0xFFEDEDE8), hgGrid = Color(0xFFEFEFEA), hgToday = Color(0xFFDC2626);
  static const hsDotRing = Color(0xFFE2E2DC), hsCheck = Color(0xFF7C3AED);

  static (Color, Color) avatarFor(String name) {
    var h = 0;
    for (final c in name.codeUnits) {
      h = (h + c) % avatars.length;
    }
    return avatars[h];
  }

  // Client profile → Plans → meal editor: `.mb-fr.on` picked food row border.
  static const pickLine = Color(0xFFD5E1FB);

  // Trainer Calendar: session kinds `k-ss` 1:1 session · `k-qc` Quick call · `k-rv` Program review (block, text, dot).
  static const kSsBg = Color(0xFFEDF7D6), kSsText = Color(0xFF3F6212), kSsDot = Color(0xFF84CC16);
  static const kQcBg = Color(0xFFE2EDFD), kQcText = Color(0xFF1E40AF), kQcDot = Color(0xFF60A5FA);
  static const kRvBg = Color(0xFFEEE8FD), kRvText = Color(0xFF5B21B6), kRvDot = Color(0xFFA78BFA);
  static const calToday = Color(0xFFE8EEFC), calTodayLine = Color(0xFFD5DEF5); // today's column and its hour lines
  static const calWeekend = Color(0xFFFAFAF8); // Sat / Sun column
  static const calOff = Color(0x09171717); // outside working hours stripes (rgba(23,23,23,.035))
  static const calOffA = Color(0xFFECECE8), calOffB = Color(0xFFF7F7F4); // legend swatch stripes
  static const calNow = Color(0xFFDC2626); // now line
  // My profile (TrainerMe): teal activity icon, ticked / locked permission chips.
  static const tlTlBg = Color(0xFFCCFBF1), tlTlFg = Color(0xFF0F766E);
  static const permOnBg = Color(0xFFECFDF3), permOnText = Color(0xFF05603A), permOffBg = Color(0xFFF4F4F2);
  // More page (AdminMoreMobile / TrainerMoreMobile, `.mb-ric` / `.mb-me`): row icon tiles and the profile card.
  static const mbBlueBg = Color(0xFFEAF2FE), mbGreenBg = Color(0xFFE7F6EC), mbGreenFg = Color(0xFF15803D);
  static const mbAmberBg = Color(0xFFFEF3E2), mbAmberFg = Color(0xFFB45309), mbPinkBg = Color(0xFFFDECF3), mbPinkFg = Color(0xFFBE185D);
  static const mbTealBg = Color(0xFFE4F5F4), mbTealFg = Color(0xFF0F766E), mbPurpleBg = Color(0xFFF1ECFD), mbPurpleFg = Color(0xFF6D28D9);
  static const mbRed = Color(0xFFC2353A), mbMeFrom = Color(0xFFEEF7FE), mbMeLine = Color(0xFFDCEBFB), mbMeRing = Color(0xFFCFE3FA);
  // Programs (`.pg-*`): card icon tones t1–t4, training day cell, archived card.
  static const pgOnBg = Color(0xFFDCE7FD), pgArchBg = Color(0xFFFBFBF9);
  static const pgTones = [
    (Color(0xFFEAF0FE), Color(0xFF1D4ED8)),
    (Color(0xFFF1EAFE), Color(0xFF5B21B6)),
    (Color(0xFFE8F6EE), Color(0xFF11663D)),
    (Color(0xFFFFF1E6), Color(0xFF9A3A10)),
  ];
  // Program builder (`.pb-*`): selected day, rest day, pill / day hover, superset tag, row and bar.
  static const pbOnBg = Color(0xFFF5F8FF), pbRestBg = Color(0xFFFAFAF8), pbPillHover = Color(0xFFE6E6E1), pbDayHover = Color(0xFFBDBDB6);
  static const pbSsTagBg = Color(0xFFF1EAFE), pbSsTagText = Color(0xFF5B21B6), pbSsRow = Color(0xFFFBF9FF), pbSsBar = Color(0xFFA78BFA);
  // a circuit (tracker P): green band, the same shape as a superset's purple one
  static const ciTagBg = Color(0xFFDDF5E8), ciText = Color(0xFF0F6E46), ciRow = Color(0xFFF4FBF7), ciBar = Color(0xFF3DB37E), ciHead = Color(0xFFE9F7EF);
  static const pbSlotHover = Color(0xFFF7FAFF);
  // Nutrition & foods (`.nu-*`): macro bar protein / carbs / fat, group chip count on dark, file tile.
  static const nuProtein = Color(0xFF2563EB), nuCarbs = Color(0xFFF59E0B), nuFat = Color(0xFF10B981), nuGroupOnN = Color(0xFFC9C9C4);
  static const nuXlBg = Color(0xFFE3F4EA);
  // Meal plan builder (`.mb-*`): target bars on target / over / under, the meal clock tile.
  static const mbBarOk = Color(0xFF10B981), mbBarOver = Color(0xFFF59E0B), mbBarUnder = Color(0xFF93B4FF);
  // Exercise pages (`.ex-*`, `.media .play`): video length pill, YouTube pill, primary muscle block, body map box.
  static const playBadge = Color(0xB8171717), ytRed = Color(0xFFE02424);
  static const exPriBg = Color(0xFFEEF3FE), exPriLine = Color(0xFFC7D7FB);
  // Habits & supplements (`.hb-*`): icon tones t1–t4 (bg, fg), picked row line, unsaved dot, save bar, phone frame,
  // preview card done line.
  static const hbTones = [
    (Color(0xFFE0EAFF), Color(0xFF1E40AF)),
    (Color(0xFFE8F6EE), Color(0xFF11663D)),
    (Color(0xFFFFF1E6), Color(0xFF9A3A10)),
    (Color(0xFFF1EAFE), Color(0xFF5B21B6)),
  ];
  static const hbOnLine = Color(0xFFD5E1FB), hbDot = Color(0xFFD97706), hbSaveBg = Color(0xFFFBFBF9), hbPhone = Color(0xFFF4F4F1);
  // Forms & check-ins (D-50): `.fm-send` / `.fm-au` bolt, `.fm-drag` handle
  static const fmBolt = Color(0xFFB45309), fmDrag = Color(0xFFC4C4BE);
  // Emails & alerts (D-52, `.em-*`): channel dots, push card, WhatsApp chat (header, wall, bubble time, text).
  static const emDotOff = Color(0xFFDADAD5), emDotOn = Color(0xFF10B981), emPushBg = Color(0xEBFFFFFF);
  static const emWaHead = Color(0xFF075E54), emWaWall = Color(0xFFECE5DD), emWaTime = Color(0xFF8A8A85), emWaText = Color(0xFF111111);

  // Settings (D-53): the brand colour swatches (`.st-sw`), the client app preview (`.st-app`, `.st-app.dark`) and the
  // integration initials (`.st-ib.whatsapp / .email / .health`).
  static const stSwatches = [
    Color(0xFF2563EB), Color(0xFF4F46E5), Color(0xFF0D9488), Color(0xFF16A34A),
    Color(0xFFEA580C), Color(0xFFDC2626), Color(0xFFDB2777), Color(0xFF111111),
  ];
  static const stApp = Color(0xFFFAFAF8), stAppDark = Color(0xFF16181D), stAppDarkLine = Color(0xFF23262D);
  static const stDarkText = Color(0xFFF2F2EF), stDarkCard = Color(0xFF20232A), stDarkCardLine = Color(0xFF2C3038);
  static const stIntTones = {
    'whatsapp': (Color(0xFFDCF8E7), Color(0xFF0B6B3A)),
    'email_domain': (Color(0xFFE0EAFF), Color(0xFF1E40AF)),
    'health': (Color(0xFFFDE7EE), Color(0xFFA3123E)),
  };
  static const hbDoneLine = Color(0xFFBFE5CF), hbIcoHover = Color(0xFFBDBDB6), hbDayOff = Color(0xFFB5B5B0);
  // Content library (`.ct-*`): kind badge on a card, round play button on the hero, article text box, phone
  // category chip count when picked.
  static const ctKbBg = Color(0xEBFFFFFF), ctPlayBtn = Color(0xB3171717), ctTextBg = Color(0xFFFBFBF9), ctChipOnN = Color(0xFFC9C9C4);
  // Invite links (`.il-*`): link card and preview box, "What she sees" box text, links list.
  static const ilCard = Color(0xFFF7F7F5), ilExplainFg = Color(0xFF1E3A8A);
  // Approvals (`.ap-*`): setup pips and ticks, Waiting colours (amber after 1 day, red after 2), empty answers box.
  static const apOn = Color(0xFF16A34A), apWaitOld = Color(0xFFB45309), apWaitLate = Color(0xFFB91C1C), apEmpty = Color(0xFFFAFAF8);
  // Trainer load bar in pick lists (`.dr-bar i`).
  static const drLoad = Color(0xFFC9C9C4);
  // Trainers (`.tr-*`): load bar at 80% or more and when full, amber numbers (3+ check-ins, adherence under 80).
  static const trLoadHi = Color(0xFFD97706), trLoadFull = Color(0xFFB91C1C), trWarn = Color(0xFFB45309);
  // Trainer profile → Access (`.tp-perm.ch`): a switch changed but not saved.
  static const tpChangedBg = Color(0xFFFFFBEB), tpChangedEdge = Color(0xFFF59E0B);
}

enum Tone { ok, warn, bad, info, neutral }

extension ToneColors on Tone {
  Color get bg => switch (this) {
        Tone.ok => AppColors.okBg,
        Tone.warn => AppColors.warnBg,
        Tone.bad => AppColors.badBg,
        Tone.info => AppColors.infoBg,
        Tone.neutral => AppColors.sub,
      };
  Color get fg => switch (this) {
        Tone.ok => AppColors.okText,
        Tone.warn => AppColors.warnText,
        Tone.bad => AppColors.badText,
        Tone.info => AppColors.infoText,
        Tone.neutral => AppColors.text2,
      };
}
