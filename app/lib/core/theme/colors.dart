import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Every colour in the app. Values come from design/screens/twv.css (:root) and docs/design.md §1.1.
/// Widgets never use a hex value directly — always one of these.
abstract final class AppColors {
  /// Dark palette on (D-107: the client app in Dark, or System with the phone dark). Staff screens stay light.
  static bool get isDark => _dark;
  static bool _dark = false;

  /// Words and icons drawn on the accent, a solid colour or a photo: white in both themes. ([white] is a surface:
  /// the cards, which turn dark in dark mode.)
  static const onAccent = Color(0xFFFFFFFF);
  /// A dark shade over a photo or video (play button, badge): the same in both themes.
  static const shade = Color(0xFF171717);

  /// Words and icons drawn on an [text]-coloured fill (the black "picked" pill, the dark button): white on the light
  /// theme, near black in the dark one, where that fill turns light.
  static Color get onInk => _dark ? const Color(0xFF111214) : const Color(0xFFFFFFFF);

  /// Switches every colour below to the light or dark set, then puts the gym's brand colour on the accent family
  /// (admin Settings → Branding, one colour for client and staff). Call [AppTheme] instead: it also rebuilds the app.
  static void load({required bool dark, Color? brand}) {
    _dark = dark;
    final d = dark;
    bg = d ? _D.bg : _L.bg;
    panel = d ? _D.panel : _L.panel;
    card = d ? _D.card : _L.card;
    sub = d ? _D.sub : _L.sub;
    hover = d ? _D.hover : _L.hover;
    line = d ? _D.line : _L.line;
    line2 = d ? _D.line2 : _L.line2;
    lineHover = d ? _D.lineHover : _L.lineHover;
    text = d ? _D.text : _L.text;
    text2 = d ? _D.text2 : _L.text2;
    muted = d ? _D.muted : _L.muted;
    accent = d ? _D.accent : _L.accent;
    accentHover = d ? _D.accentHover : _L.accentHover;
    accentSoft = d ? _D.accentSoft : _L.accentSoft;
    accentText = d ? _D.accentText : _L.accentText;
    linkHover = d ? _D.linkHover : _L.linkHover;
    accentRing = d ? _D.accentRing : _L.accentRing;
    white = d ? _D.white : _L.white;
    skelBase = d ? _D.skelBase : _L.skelBase;
    skelHi = d ? _D.skelHi : _L.skelHi;
    okBg = d ? _D.okBg : _L.okBg;
    okText = d ? _D.okText : _L.okText;
    okSolid = d ? _D.okSolid : _L.okSolid;
    warnBg = d ? _D.warnBg : _L.warnBg;
    warnText = d ? _D.warnText : _L.warnText;
    badBg = d ? _D.badBg : _L.badBg;
    badText = d ? _D.badText : _L.badText;
    badHoverBg = d ? _D.badHoverBg : _L.badHoverBg;
    infoBg = d ? _D.infoBg : _L.infoBg;
    infoText = d ? _D.infoText : _L.infoText;
    darkHover = d ? _D.darkHover : _L.darkHover;
    outlineHover = d ? _D.outlineHover : _L.outlineHover;
    tableHead = d ? _D.tableHead : _L.tableHead;
    tableHeadDt = d ? _D.tableHeadDt : _L.tableHeadDt;
    navActive = d ? _D.navActive : _L.navActive;
    caBg = d ? _D.caBg : _L.caBg;
    caWebBg = d ? _D.caWebBg : _L.caWebBg;
    caAvBg = d ? _D.caAvBg : _L.caAvBg;
    caAvText = d ? _D.caAvText : _L.caAvText;
    grab = d ? _D.grab : _L.grab;
    amberBg = d ? _D.amberBg : _L.amberBg;
    amberText = d ? _D.amberText : _L.amberText;
    amberSolid = d ? _D.amberSolid : _L.amberSolid;
    amberLine = d ? _D.amberLine : _L.amberLine;
    amberDeep = d ? _D.amberDeep : _L.amberDeep;
    sky = d ? _D.sky : _L.sky;
    skyMid = d ? _D.skyMid : _L.skyMid;
    skySoft = d ? _D.skySoft : _L.skySoft;
    skyFade = d ? _D.skyFade : _L.skyFade;
    brandSoft = d ? _D.brandSoft : _L.brandSoft;
    brandPanel = d ? _D.brandPanel : _L.brandPanel;
    purpleBg = d ? _D.purpleBg : _L.purpleBg;
    purpleText = d ? _D.purpleText : _L.purpleText;
    dotOff = d ? _D.dotOff : _L.dotOff;
    shadowSoft = d ? _D.shadowSoft : _L.shadowSoft;
    shadowBlue = d ? _D.shadowBlue : _L.shadowBlue;
    pickBg = d ? _D.pickBg : _L.pickBg;
    segTrack = d ? _D.segTrack : _L.segTrack;
    dayOff = d ? _D.dayOff : _L.dayOff;
    track = d ? _D.track : _L.track;
    tickRing = d ? _D.tickRing : _L.tickRing;
    daySubOn = d ? _D.daySubOn : _L.daySubOn;
    segOn = d ? _D.segOn : _L.segOn;
    barTrack = d ? _D.barTrack : _L.barTrack;
    warmBg = d ? _D.warmBg : _L.warmBg;
    warm = d ? _D.warm : _L.warm;
    icAmberBg = d ? _D.icAmberBg : _L.icAmberBg;
    icAmberText = d ? _D.icAmberText : _L.icAmberText;
    nextBg = d ? _D.nextBg : _L.nextBg;
    sessText = d ? _D.sessText : _L.sessText;
    heroGreen = d ? _D.heroGreen : _L.heroGreen;
    homeHero = d ? _D.homeHero : _L.homeHero;
    homeHeroDotRing = d ? _D.homeHeroDotRing : _L.homeHeroDotRing;
    weekShadow = d ? _D.weekShadow : _L.weekShadow;
    heroBlue = d ? _D.heroBlue : _L.heroBlue;
    heroGray = d ? _D.heroGray : _L.heroGray;
    heroRest = d ? _D.heroRest : _L.heroRest;
    chevron = d ? _D.chevron : _L.chevron;
    strike = d ? _D.strike : _L.strike;
    avGreenBg = d ? _D.avGreenBg : _L.avGreenBg;
    avGreenText = d ? _D.avGreenText : _L.avGreenText;
    tnBlueBg = d ? _D.tnBlueBg : _L.tnBlueBg;
    noteBg = d ? _D.noteBg : _L.noteBg;
    noteLine = d ? _D.noteLine : _L.noteLine;
    videoScrim = d ? _D.videoScrim : _L.videoScrim;
    videoDark = d ? _D.videoDark : _L.videoDark;
    bmOff = d ? _D.bmOff : _L.bmOff;
    bmStrong = d ? _D.bmStrong : _L.bmStrong;
    bmLight = d ? _D.bmLight : _L.bmLight;
    metOff = d ? _D.metOff : _L.metOff;
    valPh = d ? _D.valPh : _L.valPh;
    tickOff = d ? _D.tickOff : _L.tickOff;
    pressed = d ? _D.pressed : _L.pressed;
    doneValBg = d ? _D.doneValBg : _L.doneValBg;
    doneValLine = d ? _D.doneValLine : _L.doneValLine;
    logField = d ? _D.logField : _L.logField;
    logFieldHover = d ? _D.logFieldHover : _L.logFieldHover;
    logDoneRow = d ? _D.logDoneRow : _L.logDoneRow;
    logDoneTick = d ? _D.logDoneTick : _L.logDoneTick;
    goneGray = d ? _D.goneGray : _L.goneGray;
    goneRing = d ? _D.goneRing : _L.goneRing;
    toastStaff = d ? _D.toastStaff : _L.toastStaff;
    toastInk = d ? _D.toastInk : _L.toastInk;
    toastDel = d ? _D.toastDel : _L.toastDel;
    truncTip = d ? _D.truncTip : _L.truncTip;
    missDot = d ? _D.missDot : _L.missDot;
    missBar = d ? _D.missBar : _L.missBar;
    partDay = d ? _D.partDay : _L.partDay;
    soonBg = d ? _D.soonBg : _L.soonBg;
    missTickBg = d ? _D.missTickBg : _L.missTickBg;
    streak = d ? _D.streak : _L.streak;
    cellBg = d ? _D.cellBg : _L.cellBg;
    offA = d ? _D.offA : _L.offA;
    offB = d ? _D.offB : _L.offB;
    futCell = d ? _D.futCell : _L.futCell;
    futLine = d ? _D.futLine : _L.futLine;
    futLegend = d ? _D.futLegend : _L.futLegend;
    lowText = d ? _D.lowText : _L.lowText;
    wkBar = d ? _D.wkBar : _L.wkBar;
    wkToday = d ? _D.wkToday : _L.wkToday;
    wkHi = d ? _D.wkHi : _L.wkHi;
    replyBg = d ? _D.replyBg : _L.replyBg;
    slotOn = d ? _D.slotOn : _L.slotOn;
    slotOnLine = d ? _D.slotOnLine : _L.slotOnLine;
    figBg = d ? _D.figBg : _L.figBg;
    figText = d ? _D.figText : _L.figText;
    scrimModal = d ? _D.scrimModal : _L.scrimModal;
    scrimDrawer = d ? _D.scrimDrawer : _L.scrimDrawer;
    scrimSheet = d ? _D.scrimSheet : _L.scrimSheet;
    pxTiles = d ? _D.pxTiles : _L.pxTiles;
    pxNone = d ? _D.pxNone : _L.pxNone;
    pxNone2 = d ? _D.pxNone2 : _L.pxNone2;
    pxNoneFig = d ? _D.pxNoneFig : _L.pxNoneFig;
    pxBar = d ? _D.pxBar : _L.pxBar;
    pxBarLo = d ? _D.pxBarLo : _L.pxBarLo;
    pxBarLoOn = d ? _D.pxBarLoOn : _L.pxBarLoOn;
    pxHist = d ? _D.pxHist : _L.pxHist;
    pxGoal = d ? _D.pxGoal : _L.pxGoal;
    pxPoseBg = d ? _D.pxPoseBg : _L.pxPoseBg;
    moAvBg = d ? _D.moAvBg : _L.moAvBg;
    moAvText = d ? _D.moAvText : _L.moAvText;
    lbPlayShadow = d ? _D.lbPlayShadow : _L.lbPlayShadow;
    lbImgBg = d ? _D.lbImgBg : _L.lbImgBg;
    lbImgLine = d ? _D.lbImgLine : _L.lbImgLine;
    moBan = d ? _D.moBan : _L.moBan;
    moSwOff = d ? _D.moSwOff : _L.moSwOff;
    moBadBox = d ? _D.moBadBox : _L.moBadBox;
    moBadLine = d ? _D.moBadLine : _L.moBadLine;
    meAvBg = d ? _D.meAvBg : _L.meAvBg;
    tdNoteNew = d ? _D.tdNoteNew : _L.tdNoteNew;
    tdOkIcon = d ? _D.tdOkIcon : _L.tdOkIcon;
    tlCiBg = d ? _D.tlCiBg : _L.tlCiBg;
    tlCiFg = d ? _D.tlCiFg : _L.tlCiFg;
    tlPlBg = d ? _D.tlPlBg : _L.tlPlBg;
    tlPlFg = d ? _D.tlPlFg : _L.tlPlFg;
    tlClBg = d ? _D.tlClBg : _L.tlClBg;
    tlClFg = d ? _D.tlClFg : _L.tlClFg;
    tlChBg = d ? _D.tlChBg : _L.tlChBg;
    tlChFg = d ? _D.tlChFg : _L.tlChFg;
    avatars = d ? _D.avatars : _L.avatars;
    mediaTiles = d ? _D.mediaTiles : _L.mediaTiles;
    mediaFg = d ? _D.mediaFg : _L.mediaFg;
    changedLine = d ? _D.changedLine : _L.changedLine;
    changedBg = d ? _D.changedBg : _L.changedBg;
    tlPkBg = d ? _D.tlPkBg : _L.tlPkBg;
    tlPkFg = d ? _D.tlPkFg : _L.tlPkFg;
    hgDone = d ? _D.hgDone : _L.hgDone;
    hgOld = d ? _D.hgOld : _L.hgOld;
    hgGrid = d ? _D.hgGrid : _L.hgGrid;
    hsDotRing = d ? _D.hsDotRing : _L.hsDotRing;
    hsCheck = d ? _D.hsCheck : _L.hsCheck;
    pickLine = d ? _D.pickLine : _L.pickLine;
    kSsBg = d ? _D.kSsBg : _L.kSsBg;
    kSsText = d ? _D.kSsText : _L.kSsText;
    kSsDot = d ? _D.kSsDot : _L.kSsDot;
    kQcBg = d ? _D.kQcBg : _L.kQcBg;
    kQcText = d ? _D.kQcText : _L.kQcText;
    kQcDot = d ? _D.kQcDot : _L.kQcDot;
    kRvBg = d ? _D.kRvBg : _L.kRvBg;
    kRvText = d ? _D.kRvText : _L.kRvText;
    kRvDot = d ? _D.kRvDot : _L.kRvDot;
    calToday = d ? _D.calToday : _L.calToday;
    calTodayLine = d ? _D.calTodayLine : _L.calTodayLine;
    calWeekend = d ? _D.calWeekend : _L.calWeekend;
    calOff = d ? _D.calOff : _L.calOff;
    calOffA = d ? _D.calOffA : _L.calOffA;
    calOffB = d ? _D.calOffB : _L.calOffB;
    tlTlBg = d ? _D.tlTlBg : _L.tlTlBg;
    tlTlFg = d ? _D.tlTlFg : _L.tlTlFg;
    permOnBg = d ? _D.permOnBg : _L.permOnBg;
    permOnText = d ? _D.permOnText : _L.permOnText;
    permOffBg = d ? _D.permOffBg : _L.permOffBg;
    mbBlueBg = d ? _D.mbBlueBg : _L.mbBlueBg;
    mbGreenBg = d ? _D.mbGreenBg : _L.mbGreenBg;
    mbGreenFg = d ? _D.mbGreenFg : _L.mbGreenFg;
    mbAmberBg = d ? _D.mbAmberBg : _L.mbAmberBg;
    mbAmberFg = d ? _D.mbAmberFg : _L.mbAmberFg;
    mbPinkBg = d ? _D.mbPinkBg : _L.mbPinkBg;
    mbPinkFg = d ? _D.mbPinkFg : _L.mbPinkFg;
    mbTealBg = d ? _D.mbTealBg : _L.mbTealBg;
    mbTealFg = d ? _D.mbTealFg : _L.mbTealFg;
    mbPurpleBg = d ? _D.mbPurpleBg : _L.mbPurpleBg;
    mbPurpleFg = d ? _D.mbPurpleFg : _L.mbPurpleFg;
    mbRed = d ? _D.mbRed : _L.mbRed;
    mbMeFrom = d ? _D.mbMeFrom : _L.mbMeFrom;
    mbMeLine = d ? _D.mbMeLine : _L.mbMeLine;
    mbMeRing = d ? _D.mbMeRing : _L.mbMeRing;
    pgOnBg = d ? _D.pgOnBg : _L.pgOnBg;
    pgArchBg = d ? _D.pgArchBg : _L.pgArchBg;
    pgTones = d ? _D.pgTones : _L.pgTones;
    pbOnBg = d ? _D.pbOnBg : _L.pbOnBg;
    pbRestBg = d ? _D.pbRestBg : _L.pbRestBg;
    pbPillHover = d ? _D.pbPillHover : _L.pbPillHover;
    pbDayHover = d ? _D.pbDayHover : _L.pbDayHover;
    pbSsTagBg = d ? _D.pbSsTagBg : _L.pbSsTagBg;
    pbSsTagText = d ? _D.pbSsTagText : _L.pbSsTagText;
    pbSsRow = d ? _D.pbSsRow : _L.pbSsRow;
    pbSsBar = d ? _D.pbSsBar : _L.pbSsBar;
    ciTagBg = d ? _D.ciTagBg : _L.ciTagBg;
    ciText = d ? _D.ciText : _L.ciText;
    ciRow = d ? _D.ciRow : _L.ciRow;
    ciBar = d ? _D.ciBar : _L.ciBar;
    ciHead = d ? _D.ciHead : _L.ciHead;
    pbSlotHover = d ? _D.pbSlotHover : _L.pbSlotHover;
    nuCarbs = d ? _D.nuCarbs : _L.nuCarbs;
    nuFat = d ? _D.nuFat : _L.nuFat;
    nuGroupOnN = d ? _D.nuGroupOnN : _L.nuGroupOnN;
    nuXlBg = d ? _D.nuXlBg : _L.nuXlBg;
    mbBarOk = d ? _D.mbBarOk : _L.mbBarOk;
    mbBarOver = d ? _D.mbBarOver : _L.mbBarOver;
    mbBarUnder = d ? _D.mbBarUnder : _L.mbBarUnder;
    exPriBg = d ? _D.exPriBg : _L.exPriBg;
    exPriLine = d ? _D.exPriLine : _L.exPriLine;
    hbTones = d ? _D.hbTones : _L.hbTones;
    hbOnLine = d ? _D.hbOnLine : _L.hbOnLine;
    hbDot = d ? _D.hbDot : _L.hbDot;
    hbSaveBg = d ? _D.hbSaveBg : _L.hbSaveBg;
    hbPhone = d ? _D.hbPhone : _L.hbPhone;
    fmBolt = d ? _D.fmBolt : _L.fmBolt;
    fmDrag = d ? _D.fmDrag : _L.fmDrag;
    emDotOff = d ? _D.emDotOff : _L.emDotOff;
    emDotOn = d ? _D.emDotOn : _L.emDotOn;
    emPushBg = d ? _D.emPushBg : _L.emPushBg;
    stSwatches = d ? _D.stSwatches : _L.stSwatches;
    stIntTones = d ? _D.stIntTones : _L.stIntTones;
    hbDoneLine = d ? _D.hbDoneLine : _L.hbDoneLine;
    hbIcoHover = d ? _D.hbIcoHover : _L.hbIcoHover;
    hbDayOff = d ? _D.hbDayOff : _L.hbDayOff;
    ctKbBg = d ? _D.ctKbBg : _L.ctKbBg;
    ctTextBg = d ? _D.ctTextBg : _L.ctTextBg;
    ctChipOnN = d ? _D.ctChipOnN : _L.ctChipOnN;
    ilCard = d ? _D.ilCard : _L.ilCard;
    ilExplainFg = d ? _D.ilExplainFg : _L.ilExplainFg;
    apOn = d ? _D.apOn : _L.apOn;
    apWaitOld = d ? _D.apWaitOld : _L.apWaitOld;
    apWaitLate = d ? _D.apWaitLate : _L.apWaitLate;
    apEmpty = d ? _D.apEmpty : _L.apEmpty;
    drLoad = d ? _D.drLoad : _L.drLoad;
    trLoadHi = d ? _D.trLoadHi : _L.trLoadHi;
    trLoadFull = d ? _D.trLoadFull : _L.trLoadFull;
    trWarn = d ? _D.trWarn : _L.trWarn;
    tpChangedBg = d ? _D.tpChangedBg : _L.tpChangedBg;
    tpChangedEdge = d ? _D.tpChangedEdge : _L.tpChangedEdge;
    if (brand != null) Brand.put(brand, dark: dark);
  }

  static Color bg = _L.bg;
  static Color panel = _L.panel;
  static Color card = _L.card;
  static Color sub = _L.sub;
  static Color hover = _L.hover;
  static Color line = _L.line;
  static Color line2 = _L.line2;
  static Color lineHover = _L.lineHover;
  static Color text = _L.text;
  static Color text2 = _L.text2;
  static Color muted = _L.muted;
  static Color accent = _L.accent;
  static Color accentHover = _L.accentHover;
  static Color accentSoft = _L.accentSoft;
  static Color accentText = _L.accentText;
  static Color linkHover = _L.linkHover; // `a:hover` on the boards
  static Color accentRing = _L.accentRing;
  static Color white = _L.white;
  /// Loading placeholders (core/widgets/skeleton.dart): the shape and the light that runs over it.
  static Color skelBase = _L.skelBase, skelHi = _L.skelHi;
  static const black = _L.black; // true black (video, photo viewer), both themes

  static Color okBg = _L.okBg, okText = _L.okText, okSolid = _L.okSolid;
  static Color warnBg = _L.warnBg, warnText = _L.warnText;
  static Color badBg = _L.badBg, badText = _L.badText, badHoverBg = _L.badHoverBg;
  static Color infoBg = _L.infoBg, infoText = _L.infoText;

  static const red = _L.red, redHover = _L.redHover;
  static Color darkHover = _L.darkHover;
  static Color outlineHover = _L.outlineHover;
  static Color tableHead = _L.tableHead;
  static Color tableHeadDt = _L.tableHeadDt; // `.tbl.dt th` (My clients, Clients): uppercase head with a top line
  static Color navActive = _L.navActive;

  // Client app
  static Color caBg = _L.caBg;
  static Color caWebBg = _L.caWebBg;
  static Color caAvBg = _L.caAvBg, caAvText = _L.caAvText;
  static Color grab = _L.grab;

  // Login / setup boards (wl-*)
  static Color amberBg = _L.amberBg, amberText = _L.amberText, amberSolid = _L.amberSolid;
  static Color amberLine = _L.amberLine, amberDeep = _L.amberDeep; // off-plan chip on
  static Color sky = _L.sky, skyMid = _L.skyMid, skySoft = _L.skySoft, skyFade = _L.skyFade;
  static Color brandSoft = _L.brandSoft; // web login side panel
  static Color brandPanel = _L.brandPanel; // web login side panel middle; its edges fade into caWebBg
  static Color purpleBg = _L.purpleBg, purpleText = _L.purpleText; // ch-ic purple
  static Color dotOff = _L.dotOff; // intro slide dots
  static Color shadowSoft = _L.shadowSoft, shadowBlue = _L.shadowBlue; // intro picture card
  static Color pickBg = _L.pickBg; // selected goal / diet / option card
  static Color segTrack = _L.segTrack; // setup progress segments
  static Color dayOff = _L.dayOff;
  static const vegGreen = _L.vegGreen, eggAmber = _L.eggAmber, meatRed = _L.meatRed;
  static Color track = _L.track;

  // Client Home (ch-*)
  static Color tickRing = _L.tickRing; // empty tick / rest-day dashed ring
  static Color daySubOn = _L.daySubOn; // weekday letter on the black picked day
  static Color segOn = _L.segOn; // the picked part of a segmented control (white pill on grey)
  static Color barTrack = _L.barTrack;
  static const carbs = _L.carbs, fat = _L.fat;
  static Color warmBg = _L.warmBg, warm = _L.warm; // water
  static Color icAmberBg = _L.icAmberBg, icAmberText = _L.icAmberText;
  static Color nextBg = _L.nextBg;
  static Color sessText = _L.sessText;
  static List<Color> heroGreen = _L.heroGreen;
  // Home hero (ClientHomeHero board, Gautam picked it 2026-10-16): sky → blue gradient, white text on it.
  static List<Color> homeHero = _L.homeHero;
  static const homeHeroBtn = _L.homeHeroBtn; // bell button (white 20%)
  static Color homeHeroDotRing = _L.homeHeroDotRing;
  static const homeHeroSub = _L.homeHeroSub; // 90% white
  static Color weekShadow = _L.weekShadow; // 0 6 18 / .08 under the week strip
  static List<Color> heroBlue = _L.heroBlue;
  static List<Color> heroGray = _L.heroGray;

  /// Head of a rest day's card (Home, Train): a calm violet, not grey (Probid 11 Dec 2026).
  static List<Color> heroRest = _L.heroRest;
  static Color chevron = _L.chevron;
  static Color strike = _L.strike;
  static Color avGreenBg = _L.avGreenBg, avGreenText = _L.avGreenText;

  // Client Train / Workout logger (tn-*, cg-*, bm-*, cl-*, cr-*, cd-*)
  static Color tnBlueBg = _L.tnBlueBg;
  static Color noteBg = _L.noteBg, noteLine = _L.noteLine; // coach note in the guide
  static List<Color> videoScrim = _L.videoScrim; // under the video controls
  static List<Color> videoDark = _L.videoDark;
  static Color bmOff = _L.bmOff, bmStrong = _L.bmStrong, bmLight = _L.bmLight;
  static Color metOff = _L.metOff;
  static Color valPh = _L.valPh, tickOff = _L.tickOff, pressed = _L.pressed;
  static Color doneValBg = _L.doneValBg, doneValLine = _L.doneValLine;
  // Workout logger (Strong-like, Probid 17 Nov): white page, grey fields, green done rows.
  static Color logField = _L.logField, logFieldHover = _L.logFieldHover, logDoneRow = _L.logDoneRow, logDoneTick = _L.logDoneTick;
  static const restAmber = _L.restAmber;
  static Color goneGray = _L.goneGray, goneRing = _L.goneRing;

  // Toasts
  static Color toastStaff = _L.toastStaff, toastStaffSub = _L.toastStaffSub, toastStaffAction = _L.toastStaffAction;
  static Color toastInk = _L.toastInk;
  static const toastInfo = _L.toastInfo, toastWarn = _L.toastWarn, toastErr = _L.toastErr;
  static Color toastDel = _L.toastDel, toastDelText = _L.toastDelText;
  static Color truncTip = _L.truncTip;

  // Scrims
  // Habits & supplements board (`hk-*`)
  static Color missDot = _L.missDot; // missed day dot, legend
  static Color missBar = _L.missBar; // missed day bar
  static Color partDay = _L.partDay; // week strip: some habits missed
  static Color soonBg = _L.soonBg; // habit that starts later
  static Color missTickBg = _L.missTickBg;
  static Color streak = _L.streak;
  static Color cellBg = _L.cellBg; // stat cells, notes
  static Color offA = _L.offA, offB = _L.offB; // not started stripes
  static Color futCell = _L.futCell, futLine = _L.futLine, futLegend = _L.futLegend;
  static Color lowText = _L.lowText; // running low

  // Food board (`nv-*`)
  static const nvCarbs = _L.nvCarbs, nvFat = _L.nvFat; // macro bars on the Food page
  static Color wkBar = _L.wkBar, wkToday = _L.wkToday, wkHi = _L.wkHi; // This week bars; wkToday is also the target line

  // Check-ins board (`ck-*`)
  static Color replyBg = _L.replyBg; // coach reply under a row / in the sheet
  static List<Color> slotOn = _L.slotOn; static Color slotOnLine = _L.slotOnLine; // photo slot filled
  static List<Color> figBg = _L.figBg; static Color figText = _L.figText; // photo placeholder
  static Color scrimModal = _L.scrimModal; // rgba(23,23,23,.36)
  static Color scrimDrawer = _L.scrimDrawer; // .30
  static Color scrimSheet = _L.scrimSheet; // rgba(17,17,17,.38)
  // Progress board (`px-*`)
  static List<(Color, Color, Color)> pxTiles = _L.pxTiles;
  static Color pxNone = _L.pxNone, pxNone2 = _L.pxNone2, pxNoneFig = _L.pxNoneFig; // "No photo" stripes
  static Color pxBar = _L.pxBar, pxBarLo = _L.pxBarLo, pxBarLoOn = _L.pxBarLoOn; // adherence bars
  static Color pxHist = _L.pxHist; // older measurement bars
  static Color pxGoal = _L.pxGoal; // goal line on the weight chart
  static Color pxPoseBg = _L.pxPoseBg; // pose label on a photo
  static Color moAvBg = _L.moAvBg, moAvText = _L.moAvText; // More: the client's own avatar
  static Color lbPlayShadow = _L.lbPlayShadow; // Library video play button (0 4 16 / .16)
  static Color lbImgBg = _L.lbImgBg, lbImgLine = _L.lbImgLine; // Library image box (lb-img)
  static Color moBan = _L.moBan; // "Account deletion on …" banner (border amberLine, text amberDeep)
  static Color moSwOff = _L.moSwOff; // switch track off
  static Color moBadBox = _L.moBadBox, moBadLine = _L.moBadLine; // Delete my account box
  // Trainer dashboard board (`td-*`)
  static Color meAvBg = _L.meAvBg; // `.profile .pav` top-right avatar (text accentText, hover ring accentSoft)
  static Color tdNoteNew = _L.tdNoteNew; // unread row in the bell dropdown
  static Color tdOkIcon = _L.tdOkIcon; // "All check-ins reviewed" tick
  // `.tp-tl-ic` timeline dots by kind (Activity card): k-ci check-in, k-pl plan, k-cl client logs, k-ch session
  static Color tlCiBg = _L.tlCiBg, tlCiFg = _L.tlCiFg;
  static Color tlPlBg = _L.tlPlBg, tlPlFg = _L.tlPlFg;
  static Color tlClBg = _L.tlClBg, tlClFg = _L.tlClFg;
  static Color tlChBg = _L.tlChBg, tlChFg = _L.tlChFg;
  static const viewerBg = _L.viewerBg, viewerBtn = _L.viewerBtn, viewerBtnHover = _L.viewerBtnHover, viewerBtnDark = _L.viewerBtnDark; // full-size photo viewer

  /// Avatar pairs (bg, text), picked from the name so a person keeps their colour.
  static List<(Color, Color)> avatars = _L.avatars;

  /// Board avatar class `c1`–`c6` (the API sends it as `color` / `avatar_color`).
  static (Color, Color) avatarCode(String code) {
    final i = int.tryParse(code.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    return avatars[(i - 1).clamp(0, avatars.length - 1)];
  }

  // Client profile → Plans: `.media` exercise tiles t1–t4 (gradient from, to) and the icon on them.
  static List<(Color, Color)> mediaTiles = _L.mediaTiles;
  static Color mediaFg = _L.mediaFg;
  static Color changedLine = _L.changedLine, changedBg = _L.changedBg; // `.cp-ci.ch` changed for one client
  // Client profile → History (`.hg-*` plans chart, `.hs-*` journey) and Activity (`.tp-tl-ic.k-pk` plan rows).
  static Color tlPkBg = _L.tlPkBg, tlPkFg = _L.tlPkFg;
  static Color hgDone = _L.hgDone, hgOld = _L.hgOld, hgGrid = _L.hgGrid, hgToday = _L.hgToday;
  static Color hsDotRing = _L.hsDotRing, hsCheck = _L.hsCheck;

  static (Color, Color) avatarFor(String name) {
    var h = 0;
    for (final c in name.codeUnits) {
      h = (h + c) % avatars.length;
    }
    return avatars[h];
  }

  // Client profile → Plans → meal editor: `.mb-fr.on` picked food row border.
  static Color pickLine = _L.pickLine;

  // Trainer Calendar: session kinds `k-ss` 1:1 session · `k-qc` Quick call · `k-rv` Program review (block, text, dot).
  static Color kSsBg = _L.kSsBg, kSsText = _L.kSsText, kSsDot = _L.kSsDot;
  static Color kQcBg = _L.kQcBg, kQcText = _L.kQcText, kQcDot = _L.kQcDot;
  static Color kRvBg = _L.kRvBg, kRvText = _L.kRvText, kRvDot = _L.kRvDot;
  static Color calToday = _L.calToday, calTodayLine = _L.calTodayLine; // today's column and its hour lines
  static Color calWeekend = _L.calWeekend; // Sat / Sun column
  static Color calOff = _L.calOff; // outside working hours stripes (rgba(23,23,23,.035))
  static Color calOffA = _L.calOffA, calOffB = _L.calOffB; // legend swatch stripes
  static const calNow = _L.calNow; // now line
  // My profile (TrainerMe): teal activity icon, ticked / locked permission chips.
  static Color tlTlBg = _L.tlTlBg, tlTlFg = _L.tlTlFg;
  static Color permOnBg = _L.permOnBg, permOnText = _L.permOnText, permOffBg = _L.permOffBg;
  // More page (AdminMoreMobile / TrainerMoreMobile, `.mb-ric` / `.mb-me`): row icon tiles and the profile card.
  static Color mbBlueBg = _L.mbBlueBg, mbGreenBg = _L.mbGreenBg, mbGreenFg = _L.mbGreenFg;
  static Color mbAmberBg = _L.mbAmberBg, mbAmberFg = _L.mbAmberFg, mbPinkBg = _L.mbPinkBg, mbPinkFg = _L.mbPinkFg;
  static Color mbTealBg = _L.mbTealBg, mbTealFg = _L.mbTealFg, mbPurpleBg = _L.mbPurpleBg, mbPurpleFg = _L.mbPurpleFg;
  static Color mbRed = _L.mbRed, mbMeFrom = _L.mbMeFrom, mbMeLine = _L.mbMeLine, mbMeRing = _L.mbMeRing;
  // Programs (`.pg-*`): card icon tones t1–t4, training day cell, archived card.
  static Color pgOnBg = _L.pgOnBg, pgArchBg = _L.pgArchBg;
  static List<(Color, Color)> pgTones = _L.pgTones;
  // Program builder (`.pb-*`): selected day, rest day, pill / day hover, superset tag, row and bar.
  static Color pbOnBg = _L.pbOnBg, pbRestBg = _L.pbRestBg, pbPillHover = _L.pbPillHover, pbDayHover = _L.pbDayHover;
  static Color pbSsTagBg = _L.pbSsTagBg, pbSsTagText = _L.pbSsTagText, pbSsRow = _L.pbSsRow, pbSsBar = _L.pbSsBar;
  // a circuit (tracker P): green band, the same shape as a superset's purple one
  static Color ciTagBg = _L.ciTagBg, ciText = _L.ciText, ciRow = _L.ciRow, ciBar = _L.ciBar, ciHead = _L.ciHead;
  static Color pbSlotHover = _L.pbSlotHover;
  // Nutrition & foods (`.nu-*`): macro bar protein / carbs / fat, group chip count on dark, file tile.
  static Color nuProtein = _L.nuProtein, nuCarbs = _L.nuCarbs, nuFat = _L.nuFat, nuGroupOnN = _L.nuGroupOnN;
  static Color nuXlBg = _L.nuXlBg;
  // Meal plan builder (`.mb-*`): target bars on target / over / under, the meal clock tile.
  static Color mbBarOk = _L.mbBarOk, mbBarOver = _L.mbBarOver, mbBarUnder = _L.mbBarUnder;
  // Exercise pages (`.ex-*`, `.media .play`): video length pill, YouTube pill, primary muscle block, body map box.
  static const playBadge = _L.playBadge, ytRed = _L.ytRed;
  static Color exPriBg = _L.exPriBg, exPriLine = _L.exPriLine;
  // Habits & supplements (`.hb-*`): icon tones t1–t4 (bg, fg), picked row line, unsaved dot, save bar, phone frame,
  // preview card done line.
  static List<(Color, Color)> hbTones = _L.hbTones;
  static Color hbOnLine = _L.hbOnLine, hbDot = _L.hbDot, hbSaveBg = _L.hbSaveBg, hbPhone = _L.hbPhone;
  // Forms & check-ins (D-50): `.fm-send` / `.fm-au` bolt, `.fm-drag` handle
  static Color fmBolt = _L.fmBolt, fmDrag = _L.fmDrag;
  // Emails & alerts (D-52, `.em-*`): channel dots, push card, WhatsApp chat (header, wall, bubble time, text).
  static Color emDotOff = _L.emDotOff, emDotOn = _L.emDotOn, emPushBg = _L.emPushBg;
  static const emWaHead = _L.emWaHead, emWaWall = _L.emWaWall, emWaTime = _L.emWaTime, emWaText = _L.emWaText;

  // Settings (D-53): the brand colour swatches (`.st-sw`), the client app preview (`.st-app`, `.st-app.dark`) and the
  // integration initials (`.st-ib.whatsapp / .email / .health`).
  static List<Color> stSwatches = _L.stSwatches;
  static const stApp = _L.stApp, stAppDark = _L.stAppDark, stAppDarkLine = _L.stAppDarkLine;
  static const stDarkText = _L.stDarkText, stDarkCard = _L.stDarkCard, stDarkCardLine = _L.stDarkCardLine;
  static Map<String, (Color, Color)> stIntTones = _L.stIntTones;
  static Color hbDoneLine = _L.hbDoneLine, hbIcoHover = _L.hbIcoHover, hbDayOff = _L.hbDayOff;
  // Content library (`.ct-*`): kind badge on a card, round play button on the hero, article text box, phone
  // category chip count when picked.
  static Color ctKbBg = _L.ctKbBg, ctPlayBtn = _L.ctPlayBtn, ctTextBg = _L.ctTextBg, ctChipOnN = _L.ctChipOnN;
  // Invite links (`.il-*`): link card and preview box, "What she sees" box text, links list.
  static Color ilCard = _L.ilCard, ilExplainFg = _L.ilExplainFg;
  // Approvals (`.ap-*`): setup pips and ticks, Waiting colours (amber after 1 day, red after 2), empty answers box.
  static Color apOn = _L.apOn, apWaitOld = _L.apWaitOld, apWaitLate = _L.apWaitLate, apEmpty = _L.apEmpty;
  // Trainer load bar in pick lists (`.dr-bar i`).
  static Color drLoad = _L.drLoad;
  // Trainers (`.tr-*`): load bar at 80% or more and when full, amber numbers (3+ check-ins, adherence under 80).
  static Color trLoadHi = _L.trLoadHi, trLoadFull = _L.trLoadFull, trWarn = _L.trWarn;
  // Trainer profile → Access (`.tp-perm.ch`): a switch changed but not saved.
  static Color tpChangedBg = _L.tpChangedBg, tpChangedEdge = _L.tpChangedEdge;
}

/// The light colours: the boards' values (design/screens/twv.css). Never used directly outside [AppColors].
abstract final class _L {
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
  static const linkHover = Color(0xFF1E3A8A);
  static const accentRing = Color(0xFFBFD3FB);
  static const white = Color(0xFFFFFFFF);
  static const skelBase = Color(0xFFEDEDE9);
  static const skelHi = Color(0xFFE0E0DA);
  static const black = Color(0xFF000000);
  static const okBg = Color(0xFFE8F6EE);
  static const okText = Color(0xFF11663D);
  static const okSolid = Color(0xFF22C55E);
  static const warnBg = Color(0xFFFFF1E6);
  static const warnText = Color(0xFF9A3A10);
  static const badBg = Color(0xFFFDECEC);
  static const badText = Color(0xFFA4231B);
  static const badHoverBg = Color(0xFFF9DCDA);
  static const infoBg = Color(0xFFEAF0FE);
  static const infoText = Color(0xFF1D4ED8);
  static const red = Color(0xFFE5484D);
  static const redHover = Color(0xFFCE2C31);
  static const darkHover = Color(0xFF333333);
  static const outlineHover = Color(0xFFF6F6F3);
  static const tableHead = Color(0xFFFBFBF9);
  static const tableHeadDt = Color(0xFFF7F7F5);
  static const navActive = Color(0xFFFAFAFA);
  static const caBg = Color(0xFFFFFFFF);
  static const caWebBg = Color(0xFFFFFFFF);
  static const caAvBg = Color(0xFFE0E7FF);
  static const caAvText = Color(0xFF3730A3);
  static const grab = Color(0xFFD9D9D4);
  static const amberBg = Color(0xFFFFF4DB);
  static const amberText = Color(0xFFA15C00);
  static const amberSolid = Color(0xFFF59E0B);
  static const amberLine = Color(0xFFF6D99B);
  static const amberDeep = Color(0xFF8A5300);
  static const sky = Color(0xFF4FB8EE);
  static const skyMid = Color(0xFF2F8FE6);
  static const skySoft = Color(0xFFE3F3FD);
  static const skyFade = Color(0xFFF7FBFE);
  static const brandSoft = Color(0xFFEEF3FD);
  static const brandPanel = Color(0xFFD8E4FC);
  static const purpleBg = Color(0xFFF1ECFE);
  static const purpleText = Color(0xFF6D28D9);
  static const dotOff = Color(0xFFCBD5E1);
  static const shadowSoft = Color(0x0A171717);
  static const shadowBlue = Color(0x142563EB);
  static const pickBg = Color(0xFFF7FAFF);
  static const segTrack = Color(0xFFE4E4DF);
  static const dayOff = Color(0xFFE8E8E4);
  static const vegGreen = Color(0xFF16A34A);
  static const eggAmber = Color(0xFFD97706);
  static const meatRed = Color(0xFFB91C1C);
  static const track = Color(0xFFECECE8);
  static const tickRing = Color(0xFFCFCFC9);
  static const daySubOn = Color(0xFFC9C9C9);
  static const segOn = Color(0xFFFFFFFF);
  static const barTrack = Color(0xFFEDEDE9);
  static const carbs = Color(0xFFD9A100);
  static const fat = Color(0xFFDB2777);
  static const warmBg = Color(0xFFFFF1EA);
  static const warm = Color(0xFFFF7A45);
  static const icAmberBg = Color(0xFFFFF4E0);
  static const icAmberText = Color(0xFF9A5B00);
  static const nextBg = Color(0xFFF7F7F4);
  static const sessText = Color(0xFF1E3A8A);
  static const heroGreen = [Color(0xFFEEF6EF), Color(0xFFF8FBF8)];
  static const homeHero = [Color(0xFF4FB8EE), Color(0xFF2F8FE6), Color(0xFF2563EB)];
  static const homeHeroBtn = Color(0x33FFFFFF);
  static const homeHeroDotRing = Color(0xFF3A9DEA);
  static const homeHeroSub = Color(0xE6FFFFFF);
  static const weekShadow = Color(0x14171717);
  static const heroBlue = [Color(0xFFEAF1FE), Color(0xFFF7FAFF)];
  static const heroGray = [Color(0xFFF1F1EE), Color(0xFFFAFAF8)];
  static const heroRest = [Color(0xFFEDEAFC), Color(0xFFF9F8FF)];
  static const chevron = Color(0xFFA1A19B);
  static const strike = Color(0xFFB5B5AF);
  static const avGreenBg = Color(0xFFDCFCE7);
  static const avGreenText = Color(0xFF166534);
  static const tnBlueBg = Color(0xFFEAF1FE);
  static const noteBg = Color(0xFFE7EEFC);
  static const noteLine = Color(0xFFCFDDFA);
  static const videoScrim = [Color(0x00000000), Color(0x8C000000)];
  static const videoDark = [Color(0xFF1F2937), Color(0xFF3F4A5A)];
  static const bmOff = Color(0xFFDCDCD5);
  static const bmStrong = Color(0xFF7FA3F0);
  static const bmLight = Color(0xFFC9D8FA);
  static const metOff = Color(0xFFE5E5E0);
  static const valPh = Color(0xFFA3A39C);
  static const tickOff = Color(0xFFC9C9C3);
  static const pressed = Color(0xFFE6E6E0);
  static const doneValBg = Color(0xFFEEF9F2);
  static const doneValLine = Color(0xFFBFE8CF);
  static const logField = Color(0xFFEDEDED);
  static const logFieldHover = Color(0xFFE3E3E3);
  static const logDoneRow = Color(0xFFDDF4E4);
  static const logDoneTick = Color(0xFF2EB85C);
  static const restAmber = Color(0xFFF5B544);
  static const goneGray = Color(0xFF6B6B66);
  static const goneRing = Color(0xFFEDEDEA);
  static const toastStaff = Color(0xFF1F1F1F);
  static const toastStaffSub = Color(0xFFB5B5B0);
  static const toastStaffAction = Color(0xFF93B4FF);
  static const toastInk = Color(0xFF0E0F0C);
  static const toastInfo = Color(0xFF7CC4FF);
  static const toastWarn = Color(0xFFFFD166);
  static const toastErr = Color(0xFFFF7A45);
  static const toastDel = Color(0xFF2A2C25);
  static const toastDelText = Color(0xFFF2F3EC);
  static const truncTip = Color(0xFF1F1F22);
  static const missDot = Color(0xFFF6D2CF);
  static const missBar = Color(0xFFF2A7A3);
  static const partDay = Color(0xFFFDE7C7);
  static const soonBg = Color(0xFFFCFCFA);
  static const missTickBg = Color(0xFFFFF5F4);
  static const streak = Color(0xFFC2410C);
  static const cellBg = Color(0xFFF7F7F4);
  static const offA = Color(0xFFF3F3F0);
  static const offB = Color(0xFFFAFAF8);
  static const futCell = Color(0xFFF5F5F2);
  static const futLine = Color(0xFFD6D6D0);
  static const futLegend = Color(0xFFC9C9C3);
  static const lowText = Color(0xFF8A4B00);
  static const nvCarbs = Color(0xFF38BDF8);
  static const nvFat = Color(0xFFF97316);
  static const wkBar = Color(0xFFD7DEEA);
  static const wkToday = Color(0xFF93B4F5);
  static const wkHi = Color(0xFFFCD38A);
  static const replyBg = Color(0xFFF2F7F3);
  static const slotOn = [Color(0xFFE9F1EA), Color(0xFFD7E6DA)];
  static const slotOnLine = Color(0xFF9AD8AE);
  static const figBg = [Color(0xFFE9EEF0), Color(0xFFD5DEE2)];
  static const figText = Color(0xFF6B7B83);
  static const scrimModal = Color(0x5C171717);
  static const scrimDrawer = Color(0x4D171717);
  static const scrimSheet = Color(0x61111111);
  static const pxTiles = [(Color(0xFFEEF3FE), Color(0xFFD9E4FC), Color(0xFF7B95D6)), (Color(0xFFEDF7F1), Color(0xFFD3EEDD), Color(0xFF5E9F78)), (Color(0xFFFFF6E8), Color(0xFFFBE3BE), Color(0xFFC08A3A)), (Color(0xFFF4F0FE), Color(0xFFE1D7FB), Color(0xFF8B72CF)), ];
  static const pxNone = Color(0xFFFAFAF8);
  static const pxNone2 = Color(0xFFF3F3F0);
  static const pxNoneFig = Color(0xFFC9C9C4);
  static const pxBar = Color(0xFFA8C2F7);
  static const pxBarLo = Color(0xFFF5C46B);
  static const pxBarLoOn = Color(0xFFE39B12);
  static const pxHist = Color(0xFF93B4F8);
  static const pxGoal = Color(0xFF16A34A);
  static const pxPoseBg = Color(0xE0FFFFFF);
  static const moAvBg = Color(0xFFFFE4D6);
  static const moAvText = Color(0xFF9A3412);
  static const lbPlayShadow = Color(0x29171717);
  static const lbImgBg = Color(0xFFF3FAF5);
  static const lbImgLine = Color(0xFFCFE9D9);
  static const moBan = Color(0xFFFFF8E6);
  static const moSwOff = Color(0xFFD9D9D4);
  static const moBadBox = Color(0xFFFFFAFA);
  static const moBadLine = Color(0xFFF3C6C7);
  static const meAvBg = Color(0xFFDCE6FB);
  static const tdNoteNew = Color(0xFFF3F7FF);
  static const tdOkIcon = Color(0xFF027A48);
  static const tlCiBg = Color(0xFFDBEAFE);
  static const tlCiFg = Color(0xFF1D4ED8);
  static const tlPlBg = Color(0xFFEDE9FE);
  static const tlPlFg = Color(0xFF6D28D9);
  static const tlClBg = Color(0xFFDCFCE7);
  static const tlClFg = Color(0xFF15803D);
  static const tlChBg = Color(0xFFFEF3C7);
  static const tlChFg = Color(0xFFB45309);
  static const viewerBg = Color(0xF0111111);
  static const viewerBtn = Color(0x29FFFFFF);
  static const viewerBtnHover = Color(0x47FFFFFF);
  static const viewerBtnDark = Color(0x8C111111);
  static const avatars = [ (Color(0xFFE0EAFF), Color(0xFF1E40AF)), (Color(0xFFE8F6EE), Color(0xFF11663D)), (Color(0xFFFFF1E6), Color(0xFF9A3A10)), (Color(0xFFF1EAFE), Color(0xFF5B21B6)), (Color(0xFFFDECF3), Color(0xFF9D174D)), (Color(0xFFE6F6F8), Color(0xFF0E6874)), ];
  static const mediaTiles = [ (Color(0xFFE8EDF7), Color(0xFFD3DCEC)), (Color(0xFFEEF0E8), Color(0xFFDADFCF)), (Color(0xFFF3ECE6), Color(0xFFE4D6CA)), (Color(0xFFECE9F4), Color(0xFFD8D2E8)), ];
  static const mediaFg = Color(0x47171717);
  static const changedLine = Color(0xFF9DB8F5);
  static const changedBg = Color(0xFFF6F9FF);
  static const tlPkBg = Color(0xFFFCE7F3);
  static const tlPkFg = Color(0xFFBE185D);
  static const hgDone = Color(0xFFDCEBDF);
  static const hgOld = Color(0xFFEDEDE8);
  static const hgGrid = Color(0xFFEFEFEA);
  static const hgToday = Color(0xFFDC2626);
  static const hsDotRing = Color(0xFFE2E2DC);
  static const hsCheck = Color(0xFF7C3AED);
  static const pickLine = Color(0xFFD5E1FB);
  static const kSsBg = Color(0xFFEDF7D6);
  static const kSsText = Color(0xFF3F6212);
  static const kSsDot = Color(0xFF84CC16);
  static const kQcBg = Color(0xFFE2EDFD);
  static const kQcText = Color(0xFF1E40AF);
  static const kQcDot = Color(0xFF60A5FA);
  static const kRvBg = Color(0xFFEEE8FD);
  static const kRvText = Color(0xFF5B21B6);
  static const kRvDot = Color(0xFFA78BFA);
  static const calToday = Color(0xFFE8EEFC);
  static const calTodayLine = Color(0xFFD5DEF5);
  static const calWeekend = Color(0xFFFAFAF8);
  static const calOff = Color(0x09171717);
  static const calOffA = Color(0xFFECECE8);
  static const calOffB = Color(0xFFF7F7F4);
  static const calNow = Color(0xFFDC2626);
  static const tlTlBg = Color(0xFFCCFBF1);
  static const tlTlFg = Color(0xFF0F766E);
  static const permOnBg = Color(0xFFECFDF3);
  static const permOnText = Color(0xFF05603A);
  static const permOffBg = Color(0xFFF4F4F2);
  static const mbBlueBg = Color(0xFFEAF2FE);
  static const mbGreenBg = Color(0xFFE7F6EC);
  static const mbGreenFg = Color(0xFF15803D);
  static const mbAmberBg = Color(0xFFFEF3E2);
  static const mbAmberFg = Color(0xFFB45309);
  static const mbPinkBg = Color(0xFFFDECF3);
  static const mbPinkFg = Color(0xFFBE185D);
  static const mbTealBg = Color(0xFFE4F5F4);
  static const mbTealFg = Color(0xFF0F766E);
  static const mbPurpleBg = Color(0xFFF1ECFD);
  static const mbPurpleFg = Color(0xFF6D28D9);
  static const mbRed = Color(0xFFC2353A);
  static const mbMeFrom = Color(0xFFEEF7FE);
  static const mbMeLine = Color(0xFFDCEBFB);
  static const mbMeRing = Color(0xFFCFE3FA);
  static const pgOnBg = Color(0xFFDCE7FD);
  static const pgArchBg = Color(0xFFFBFBF9);
  static const pgTones = [ (Color(0xFFEAF0FE), Color(0xFF1D4ED8)), (Color(0xFFF1EAFE), Color(0xFF5B21B6)), (Color(0xFFE8F6EE), Color(0xFF11663D)), (Color(0xFFFFF1E6), Color(0xFF9A3A10)), ];
  static const pbOnBg = Color(0xFFF5F8FF);
  static const pbRestBg = Color(0xFFFAFAF8);
  static const pbPillHover = Color(0xFFE6E6E1);
  static const pbDayHover = Color(0xFFBDBDB6);
  static const pbSsTagBg = Color(0xFFF1EAFE);
  static const pbSsTagText = Color(0xFF5B21B6);
  static const pbSsRow = Color(0xFFFBF9FF);
  static const pbSsBar = Color(0xFFA78BFA);
  static const ciTagBg = Color(0xFFDDF5E8);
  static const ciText = Color(0xFF0F6E46);
  static const ciRow = Color(0xFFF4FBF7);
  static const ciBar = Color(0xFF3DB37E);
  static const ciHead = Color(0xFFE9F7EF);
  static const pbSlotHover = Color(0xFFF7FAFF);
  static const nuProtein = Color(0xFF2563EB);
  static const nuCarbs = Color(0xFFF59E0B);
  static const nuFat = Color(0xFF10B981);
  static const nuGroupOnN = Color(0xFFC9C9C4);
  static const nuXlBg = Color(0xFFE3F4EA);
  static const mbBarOk = Color(0xFF10B981);
  static const mbBarOver = Color(0xFFF59E0B);
  static const mbBarUnder = Color(0xFF93B4FF);
  static const playBadge = Color(0xB8171717);
  static const ytRed = Color(0xFFE02424);
  static const exPriBg = Color(0xFFEEF3FE);
  static const exPriLine = Color(0xFFC7D7FB);
  static const hbTones = [ (Color(0xFFE0EAFF), Color(0xFF1E40AF)), (Color(0xFFE8F6EE), Color(0xFF11663D)), (Color(0xFFFFF1E6), Color(0xFF9A3A10)), (Color(0xFFF1EAFE), Color(0xFF5B21B6)), ];
  static const hbOnLine = Color(0xFFD5E1FB);
  static const hbDot = Color(0xFFD97706);
  static const hbSaveBg = Color(0xFFFBFBF9);
  static const hbPhone = Color(0xFFF4F4F1);
  static const fmBolt = Color(0xFFB45309);
  static const fmDrag = Color(0xFFC4C4BE);
  static const emDotOff = Color(0xFFDADAD5);
  static const emDotOn = Color(0xFF10B981);
  static const emPushBg = Color(0xEBFFFFFF);
  static const emWaHead = Color(0xFF075E54);
  static const emWaWall = Color(0xFFECE5DD);
  static const emWaTime = Color(0xFF8A8A85);
  static const emWaText = Color(0xFF111111);
  static const stSwatches = [ Color(0xFF2563EB), Color(0xFF4F46E5), Color(0xFF0D9488), Color(0xFF16A34A), Color(0xFFEA580C), Color(0xFFDC2626), Color(0xFFDB2777), Color(0xFF111111), ];
  static const stApp = Color(0xFFFAFAF8);
  static const stAppDark = Color(0xFF16181D);
  static const stAppDarkLine = Color(0xFF23262D);
  static const stDarkText = Color(0xFFF2F2EF);
  static const stDarkCard = Color(0xFF20232A);
  static const stDarkCardLine = Color(0xFF2C3038);
  static const stIntTones = { 'whatsapp': (Color(0xFFDCF8E7), Color(0xFF0B6B3A)), 'email_domain': (Color(0xFFE0EAFF), Color(0xFF1E40AF)), 'health': (Color(0xFFFDE7EE), Color(0xFFA3123E)), };
  static const hbDoneLine = Color(0xFFBFE5CF);
  static const hbIcoHover = Color(0xFFBDBDB6);
  static const hbDayOff = Color(0xFFB5B5B0);
  static const ctKbBg = Color(0xEBFFFFFF);
  static const ctPlayBtn = Color(0xB3171717);
  static const ctTextBg = Color(0xFFFBFBF9);
  static const ctChipOnN = Color(0xFFC9C9C4);
  static const ilCard = Color(0xFFF7F7F5);
  static const ilExplainFg = Color(0xFF1E3A8A);
  static const apOn = Color(0xFF16A34A);
  static const apWaitOld = Color(0xFFB45309);
  static const apWaitLate = Color(0xFFB91C1C);
  static const apEmpty = Color(0xFFFAFAF8);
  static const drLoad = Color(0xFFC9C9C4);
  static const trLoadHi = Color(0xFFD97706);
  static const trLoadFull = Color(0xFFB91C1C);
  static const trWarn = Color(0xFFB45309);
  static const tpChangedBg = Color(0xFFFFFBEB);
  static const tpChangedEdge = Color(0xFFF59E0B);
}

/// The dark colours (client app dark mode, D-107): picked by hand for the surfaces, text, lines and accent; the
/// tints and tones are the light ones turned dark (same hue, low lightness for a fill, high for text).
abstract final class _D {
  static const bg = Color(0xFF0F1012);
  static const panel = Color(0xFF17181B);
  static const card = Color(0xFF17181B);
  static const sub = Color(0xFF222327);
  static const hover = Color(0xFF1C2333);
  static const line = Color(0xFF2A2B30);
  static const line2 = Color(0xFF36373D);
  static const lineHover = Color(0xFF4A4B52);
  static const text = Color(0xFFF2F2F3);
  static const text2 = Color(0xFFD0D0D5);
  static const muted = Color(0xFF9B9BA3);
  static const accent = Color(0xFF3B76F0);
  static const accentHover = Color(0xFF5B8CF3);
  static const accentSoft = Color(0xFF1A2540);
  static const accentText = Color(0xFF8DB0FA);
  static const linkHover = Color(0xFFB3CBFC);
  static const accentRing = Color(0xFF2C4378);
  static const white = Color(0xFF17181B);
  static const skelBase = Color(0xFF222327);
  static const skelHi = Color(0xFF2C2D32);
  static const okBg = Color(0xFF203428);
  static const okText = Color(0xFF9DEFC7);
  static const okSolid = Color(0xFF2FCB68);
  static const warnBg = Color(0xFF34261A);
  static const warnText = Color(0xFFF3AC8C);
  static const badBg = Color(0xFF321919);
  static const badText = Color(0xFFEC938E);
  static const badHoverBg = Color(0xFF3D211F);
  static const infoBg = Color(0xFF1A2540);
  static const infoText = Color(0xFF8DB0FA);
  static const darkHover = Color(0xFFD6D6DA);
  static const outlineHover = Color(0xFF1F2023);
  static const tableHead = Color(0xFF1A1B1E);
  static const tableHeadDt = Color(0xFF1A1B1E);
  static const navActive = Color(0xFF1D1E21);
  static const caBg = Color(0xFF0F1012);
  static const caWebBg = Color(0xFF0F1012);
  static const caAvBg = Color(0xFF1C2237);
  static const caAvText = Color(0xFF3F37BB);
  static const grab = Color(0xFF3A3B40);
  static const amberBg = Color(0xFF39311D);
  static const amberText = Color(0xFFF6C88C);
  static const amberSolid = Color(0xFFF6AA28);
  static const amberLine = Color(0xFFF3CD7C);
  static const amberDeep = Color(0xFFF6CE91);
  static const sky = Color(0xFF6BC3F1);
  static const skyMid = Color(0xFF4A9EE9);
  static const skySoft = Color(0xFF1C2C37);
  static const skyFade = Color(0xFF17232D);
  static const brandSoft = Color(0xFF161D2E);
  static const brandPanel = Color(0xFF1C2742);
  static const purpleBg = Color(0xFF201932);
  static const purpleText = Color(0xFF7F42DE);
  static const dotOff = Color(0xFF333B44);
  static const shadowSoft = Color(0x33000000);
  static const shadowBlue = Color(0x14000000);
  static const pickBg = Color(0xFF18213A);
  static const segTrack = Color(0xFF2A2B30);
  static const dayOff = Color(0xFF2A2B30);
  static const track = Color(0xFF26272B);
  static const tickRing = Color(0xFF44454B);
  static const daySubOn = Color(0xFF5A5B61);
  static const segOn = Color(0xFF34353B);
  static const barTrack = Color(0xFF26272B);
  static const warmBg = Color(0xFF322219);
  static const warm = Color(0xFFFF9064);
  static const icAmberBg = Color(0xFF372D1C);
  static const icAmberText = Color(0xFFF6CB8E);
  static const nextBg = Color(0xFF1B1C1F);
  static const sessText = Color(0xFF97ACE8);
  static const heroGreen = [Color(0xFF212E23), Color(0xFF1D281D)];
  static const homeHero = [Color(0xFF2F86CF), Color(0xFF2768C9), Color(0xFF1F4DB0)];
  static const homeHeroDotRing = Color(0xFF3A9DEA);
  static const weekShadow = Color(0x40000000);
  static const heroBlue = [Color(0xFF1A2333), Color(0xFF161F2C)];
  static const heroGray = [Color(0xFF272720), Color(0xFF262620)];
  static const heroRest = [Color(0xFF26223A), Color(0xFF1F1C2E)];
  static const chevron = Color(0xFF6E6F76);
  static const strike = Color(0xFF6E6F76);
  static const avGreenBg = Color(0xFF1D3A27);
  static const avGreenText = Color(0xFFA1EABD);
  static const tnBlueBg = Color(0xFF1A2333);
  static const noteBg = Color(0xFF1B2435);
  static const noteLine = Color(0xFF212B41);
  static const videoScrim = [Color(0x00000000), Color(0x8C000000)];
  static const videoDark = [Color(0xFF1F2937), Color(0xFF3F4A5A)];
  static const bmOff = Color(0xFF3D3D33);
  static const bmStrong = Color(0xFF7FA3F0);
  static const bmLight = Color(0xFF222D44);
  static const metOff = Color(0xFF33332B);
  static const valPh = Color(0xFF6E6F76);
  static const tickOff = Color(0xFF4A4B52);
  static const pressed = Color(0xFF2A2B30);
  static const doneValBg = Color(0xFF1C3124);
  static const doneValLine = Color(0xFF2D4D3A);
  static const logField = Color(0xFF242529);
  static const logFieldHover = Color(0xFF2C2D32);
  static const logDoneRow = Color(0xFF12301F);
  static const logDoneTick = Color(0xFF34C46A);
  static const goneGray = Color(0xFFA5A5A1);
  static const goneRing = Color(0xFF2A2A24);
  static const toastStaff = Color(0xFF2A2B30);
  static const toastInk = Color(0xFF2A2B30);
  static const toastDel = Color(0xFF2A2B30);
  static const truncTip = Color(0xFF2A2B30);
  static const missDot = Color(0xFF432422);
  static const missBar = Color(0xFFED8782);
  static const partDay = Color(0xFF443622);
  static const soonBg = Color(0xFF1A1B1E);
  static const missTickBg = Color(0xFF2E1917);
  static const streak = Color(0xFFDF4B0E);
  static const cellBg = Color(0xFF1D1E21);
  static const offA = Color(0xFF1F2023);
  static const offB = Color(0xFF1A1B1E);
  static const futCell = Color(0xFF1D1E21);
  static const futLine = Color(0xFF3A3B40);
  static const futLegend = Color(0xFF44454B);
  static const lowText = Color(0xFFF6C891);
  static const wkBar = Color(0xFF2B323D);
  static const wkToday = Color(0xFF7CA4F3);
  static const wkHi = Color(0xFFFBCB74);
  static const replyBg = Color(0xFF212B23);
  static const slotOn = [Color(0xFF263027), Color(0xFF2F3C31)];
  static const slotOnLine = Color(0xFF98D7AC);
  static const figBg = [Color(0xFF272D30), Color(0xFF323A3D)];
  static const figText = Color(0xFF8A989F);
  static const scrimModal = Color(0x99000000);
  static const scrimDrawer = Color(0x80000000);
  static const scrimSheet = Color(0x99000000);
  static const pxTiles = [(Color(0xFF192031), Color(0xFF1E273C), Color(0xFF92A8DD)), (Color(0xFF1F3026), Color(0xFF274131), Color(0xFF71AB88)), (Color(0xFF33291A), Color(0xFF493B25), Color(0xFFCA984F)), (Color(0xFF1F1830), Color(0xFF271F3D), Color(0xFF9E89D7)), ];
  static const pxNone = Color(0xFF1A1B1E);
  static const pxNone2 = Color(0xFF1F2023);
  static const pxNoneFig = Color(0xFF44454B);
  static const pxBar = Color(0xFF2B3955);
  static const pxBarLo = Color(0xFFF6CA79);
  static const pxBarLoOn = Color(0xFFEEA926);
  static const pxHist = Color(0xFF79A2F6);
  static const pxGoal = Color(0xFF8CEFB1);
  static const pxPoseBg = Color(0xE017181B);
  static const moAvBg = Color(0xFF3C281E);
  static const moAvText = Color(0xFFF2A68D);
  static const lbPlayShadow = Color(0x40000000);
  static const lbImgBg = Color(0xFF1C2D21);
  static const lbImgLine = Color(0xFF2C4235);
  static const moBan = Color(0xFF342D1A);
  static const moSwOff = Color(0xFF3A3B40);
  static const moBadBox = Color(0xFF2B1616);
  static const moBadLine = Color(0xFF492525);
  static const meAvBg = Color(0xFF1E273B);
  static const tdNoteNew = Color(0xFF171F2E);
  static const tdOkIcon = Color(0xFF94F6CE);
  static const tlCiBg = Color(0xFF1D293A);
  static const tlCiFg = Color(0xFF305FE3);
  static const tlPlBg = Color(0xFF1F1A33);
  static const tlPlFg = Color(0xFF7F42DE);
  static const tlClBg = Color(0xFF1D3A27);
  static const tlClFg = Color(0xFF97EEB7);
  static const tlChBg = Color(0xFF433D22);
  static const tlChFg = Color(0xFFF5B685);
  static const avatars = [ (Color(0xFF1C2537), Color(0xFF224AC9)), (Color(0xFF203428), Color(0xFF9DEFC7)), (Color(0xFF34261A), Color(0xFFF3AC8C)), (Color(0xFF231A33), Color(0xFF6826D0)), (Color(0xFF321924), Color(0xFFEE8EB5)), (Color(0xFF1D3437), Color(0xFF97E8F2)), ];
  static const mediaTiles = [ (Color(0xFF1E2634), Color(0xFF293140)), (Color(0xFF2E3127), Color(0xFF3D4134)), (Color(0xFF342B23), Color(0xFF453A30)), (Color(0xFF272232), Color(0xFF322D40)), ];
  static const mediaFg = Color(0x66FFFFFF);
  static const changedLine = Color(0xFF7DA1F2);
  static const changedBg = Color(0xFF171E2D);
  static const tlPkBg = Color(0xFF351B2A);
  static const tlPkFg = Color(0xFFD91B6A);
  static const hgDone = Color(0xFF2A392D);
  static const hgOld = Color(0xFF2D2D23);
  static const hgGrid = Color(0xFF2C2C21);
  static const hsDotRing = Color(0xFF37372E);
  static const hsCheck = Color(0xFF8F56F0);
  static const pickLine = Color(0xFF1F293E);
  static const kSsBg = Color(0xFF364020);
  static const kSsText = Color(0xFFCBED9F);
  static const kSsDot = Color(0xFF96E61A);
  static const kQcBg = Color(0xFF1C2737);
  static const kQcText = Color(0xFF224AC9);
  static const kQcDot = Color(0xFF75B1FB);
  static const kRvBg = Color(0xFF221A34);
  static const kRvText = Color(0xFF6826D0);
  static const kRvDot = Color(0xFF9776F9);
  static const calToday = Color(0xFF1B2235);
  static const calTodayLine = Color(0xFF212A41);
  static const calWeekend = Color(0xFF1C1D20);
  static const calOff = Color(0x0DFFFFFF);
  static const calOffA = Color(0xFF26272B);
  static const calOffB = Color(0xFF1E1F22);
  static const tlTlBg = Color(0xFF21423B);
  static const tlTlFg = Color(0xFF97F2EB);
  static const permOnBg = Color(0xFF193224);
  static const permOnText = Color(0xFF9AF7D0);
  static const permOffBg = Color(0xFF23231E);
  static const mbBlueBg = Color(0xFF1A2433);
  static const mbGreenBg = Color(0xFF203527);
  static const mbGreenFg = Color(0xFF97EEB7);
  static const mbAmberBg = Color(0xFF372C1C);
  static const mbAmberFg = Color(0xFFF5B685);
  static const mbPinkBg = Color(0xFF321924);
  static const mbPinkFg = Color(0xFFD91B6A);
  static const mbTealBg = Color(0xFF213735);
  static const mbTealFg = Color(0xFF97F2EB);
  static const mbPurpleBg = Color(0xFF211932);
  static const mbPurpleFg = Color(0xFF7F42DE);
  static const mbRed = Color(0xFFCD484D);
  static const mbMeFrom = Color(0xFF192631);
  static const mbMeLine = Color(0xFF1E2C3B);
  static const mbMeRing = Color(0xFF213041);
  static const pgOnBg = Color(0xFF1D273A);
  static const pgArchBg = Color(0xFF26261E);
  static const pgTones = [ (Color(0xFF1A2133), Color(0xFF305FE3)), (Color(0xFF231A33), Color(0xFF6826D0)), (Color(0xFF203428), Color(0xFF9DEFC7)), (Color(0xFF34261A), Color(0xFFF3AC8C)), ];
  static const pbOnBg = Color(0xFF171E2D);
  static const pbRestBg = Color(0xFF262620);
  static const pbPillHover = Color(0xFF33332A);
  static const pbDayHover = Color(0xFF56564E);
  static const pbSsTagBg = Color(0xFF231A33);
  static const pbSsTagText = Color(0xFF6826D0);
  static const pbSsRow = Color(0xFF1D162B);
  static const pbSsBar = Color(0xFF9776F9);
  static const ciTagBg = Color(0xFF203C2D);
  static const ciText = Color(0xFF99F1CC);
  static const ciRow = Color(0xFF1B2D23);
  static const ciBar = Color(0xFF4CC28D);
  static const ciHead = Color(0xFF1F3428);
  static const pbSlotHover = Color(0xFF161F2C);
  static const nuCarbs = Color(0xFFF6AA28);
  static const nuFat = Color(0xFF12D595);
  static const nuGroupOnN = Color(0xFF484842);
  static const nuXlBg = Color(0xFF22372A);
  static const mbBarOk = Color(0xFF12D595);
  static const mbBarOver = Color(0xFFF6AA28);
  static const mbBarUnder = Color(0xFF709CFF);
  static const exPriBg = Color(0xFF192031);
  static const exPriLine = Color(0xFF232D45);
  static const hbTones = [ (Color(0xFF1C2537), Color(0xFF224AC9)), (Color(0xFF203428), Color(0xFF9DEFC7)), (Color(0xFF34261A), Color(0xFFF3AC8C)), (Color(0xFF231A33), Color(0xFF6826D0)), ];
  static const hbOnLine = Color(0xFF1F293E);
  static const hbDot = Color(0xFFF78707);
  static const hbSaveBg = Color(0xFF26261E);
  static const hbPhone = Color(0xFF25251D);
  static const fmBolt = Color(0xFFF5B685);
  static const fmDrag = Color(0xFF4E4E47);
  static const emDotOff = Color(0xFF3D3D36);
  static const emDotOn = Color(0xFF12D595);
  static const emPushBg = Color(0xEB17181B);
  static const stSwatches = [ Color(0xFF2563EB), Color(0xFF4F46E5), Color(0xFF0D9488), Color(0xFF16A34A), Color(0xFFEA580C), Color(0xFFDC2626), Color(0xFFDB2777), Color(0xFF111111), ];
  static const stIntTones = { 'whatsapp': (Color(0xFF1E3C2A), Color(0xFF98F4C5)), 'email_domain': (Color(0xFF1C2537), Color(0xFF224AC9)), 'health': (Color(0xFF351B23), Color(0xFFF28AAA)), };
  static const hbDoneLine = Color(0xFF304D3C);
  static const hbIcoHover = Color(0xFF56564E);
  static const hbDayOff = Color(0xFF5C5C56);
  static const ctKbBg = Color(0xEB17181B);
  static const ctTextBg = Color(0xFF26261E);
  static const ctChipOnN = Color(0xFF484842);
  static const ilCard = Color(0xFF21211A);
  static const ilExplainFg = Color(0xFF97ACE8);
  static const apOn = Color(0xFF8CEFB1);
  static const apWaitOld = Color(0xFFF5B685);
  static const apWaitLate = Color(0xFFD42020);
  static const apEmpty = Color(0xFF262620);
  static const drLoad = Color(0xFF484842);
  static const trLoadHi = Color(0xFFF78707);
  static const trLoadFull = Color(0xFFD42020);
  static const trWarn = Color(0xFFF5B685);
  static const tpChangedBg = Color(0xFF322D19);
  static const tpChangedEdge = Color(0xFFF6AA28);
}


/// The gym's brand colour (admin Settings → Branding) on the accent family. The default blue keeps the boards'
/// exact values; any other colour gets the same family worked out from its hue, light or dark.
abstract final class Brand {
  static const standard = Color(0xFF2563EB);
  static const hex = '#2563EB';

  static void put(Color b, {required bool dark}) {
    if (b.toARGB32() == standard.toARGB32()) return;
    final h = HSLColor.fromColor(b);
    Color at(double l, {double sat = 1}) => h.withLightness(l.clamp(0.0, 1.0)).withSaturation((h.saturation * sat).clamp(0.0, 1.0)).toColor();
    if (!dark) {
      // a very light brand colour would not hold white text: keep the button dark enough
      final base = h.lightness > .6 ? at(.5) : b;
      final bl = HSLColor.fromColor(base).lightness;
      AppColors.accent = base;
      AppColors.accentHover = at(bl - .08);
      AppColors.accentText = at(math.min(bl, .45) - .05);
      AppColors.linkHover = at(math.min(bl, .45) - .15);
      AppColors.accentSoft = at(.95, sat: .9);
      AppColors.accentRing = at(.86, sat: .8);
      AppColors.hover = at(.96, sat: .8);
      AppColors.infoBg = AppColors.accentSoft;
      AppColors.infoText = AppColors.accentText;
      AppColors.pickBg = at(.985, sat: .9);
      AppColors.pickLine = at(.9, sat: .8);
      AppColors.brandSoft = at(.96, sat: .7);
      AppColors.brandPanel = at(.9, sat: .7);
      AppColors.homeHero = [at(bl + .2, sat: .9), at(bl + .1), base];
      AppColors.homeHeroDotRing = at(bl + .12);
    } else {
      final al = h.lightness.clamp(.5, .62);
      AppColors.accent = at(al);
      AppColors.accentHover = at(al + .08);
      AppColors.accentText = at(.76, sat: .85);
      AppColors.linkHover = at(.84, sat: .85);
      AppColors.accentSoft = at(.16, sat: .45);
      AppColors.accentRing = at(.3, sat: .45);
      AppColors.hover = at(.14, sat: .35);
      AppColors.infoBg = AppColors.accentSoft;
      AppColors.infoText = AppColors.accentText;
      AppColors.pickBg = at(.13, sat: .4);
      AppColors.pickLine = at(.28, sat: .45);
      AppColors.brandSoft = at(.12, sat: .35);
      AppColors.brandPanel = at(.17, sat: .4);
      AppColors.homeHero = [at(al - .05, sat: .9), at(al - .12), at(al - .2)];
      AppColors.homeHeroDotRing = at(al);
    }
  }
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
