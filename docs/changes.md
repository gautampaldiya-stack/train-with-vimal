# Changes log — kya tha → kya hua

Jab bhi pehle ka koi decision, design ya rule badle, yahan **sabse upar** ek naya entry add karo (newest first). Saath mein jo docs, screens ya code affect hue, unhe usi commit mein update karo. Bade change ke liye `decisions/` mein detailed file bhi banao.

**Naya entry ka format (copy karo):**

```md
### YYYY-MM-DD · <Area> — <short title>
- **Pehle:** …
- **Ab:** …
- **Kyun:** …
- **Updated:** docs / screens / code ki list · Decision D-xx
```

### 2027-01-01 · Rest / missed din par doosre din ka workout log (D-137)
- **Pehle:** Thursday rest tha aur us din Friday (aaj) ka workout kiya, to log karne ka rasta nahi tha: Thursday tap karne par sirf rest message, aur Remaining me aaj ka workout dikhta hi nahi tha.
- **Ab:** is hafte ka khali pichla din (rest ya missed) → **Log a workout ▾** (missed din par **Log another ▾**): aaj ka, aage ke din aur baaki missed workouts ki list, har ek "Counts for <uska din>". Remaining me aaj ka workout bhi ("TODAY'S WORKOUT") → Start as ▾ → Log on Thursday · Counts for today. Friday ka Thursday par log hone ke baad aaj khali hai, to Saturday ka aaj shuru ho sakta hai.
- **Kyun:** Probid 1 Jan 2027. Follow-up: day card ka shadow halka; phone par "This week" line + bars hataye, remaining count Remaining button par, "n of m done" Train title ke right me.
- **Updated:** backend services (remaining_workouts with_today, log_here), views (me/train `log_here`, remaining), tests test_log_here_jan1 + test_catch_up_dec9; app train_remaining.dart (logWorkoutOn, showLogHereMenu), train_screen.dart, train_model.dart; api-endpoints, behaviour, status, CURRENT, WORK-TRACKER AR, memory · Decision D-137

### 2026-12-31 · Home Yesterday's check-in ab kal par hi save hota hai (D-136)
- **Pehle:** Home card → "Yesterday's check-in" → Fill now: page aaj (Thu, 31 Dec) ka khulta tha aur Send karne par check-in aaj ka save hota tha.
- **Ab:** page "Yesterday, Wed, 30 Dec" dikhata hai aur kal ki date par hi save hota hai. Aaj wali row pehle jaisi.
- **Kyun:** Probid 31 Dec. Cause: daily page ke neeche bana `/checkins` page `day` nahi padhta tha aur picked day ko today kar deta tha.
- **Updated:** app router.dart; CURRENT, WORK-TRACKER AQ · Decision D-136

### 2026-12-31 · Food page se "This week" card hataya (D-135)
- **Pehle:** Food page par Today's calories ke neeche "This week" card tha (saat din ke bars, target line, avg kcal / protein, chune din ke numbers).
- **Ab:** card nahi hai. Food page: strip → Today's calories → Water → My plan / Food log. Phone aur web dono. Pichle din ke numbers ab strip me din tap karke milte hain (wahi Today's calories card us din ka dikhata hai), aur History me.
- **Kyun:** Probid 31 Dec: "food me se this weeks wala card hatao".
- **Updated:** app food_screen.dart (_weekCard, _DashLine hataye), food_model.dart (weekSel, pickWeek hataye); server ka `week` data waisa hi (strip use karta hai); behaviour.md, status.md, CURRENT, WORK-TRACKER AQ · Decision D-136

### 2026-12-29 · Log / Edit workout page par bhi rest countdown (D-134)
- **Pehle:** Remaining → "Log for Monday" (aur Edit workout) page par set tick karne par koi timer nahi chalta tha, sirf rest line (5 Dec se aise hi bana tha).
- **Ab:** tick karte hi live logger jaisi rest sheet: ring, −15 / Pause / +15, Edit, Reset, Skip, Next up. Sheet chhupao to set ke neeche blue bar chalta rehta hai (tap = sheet wapas). Untick / page band = timer band. Khatam hone par bell + "Rest is over".
- **Kyun:** Probid 29 Dec: "jaise normal start workout wale karte… timer to aana hi chahiye sabhi me".
- **Updated:** app workout_edit.dart, logger_menus.dart (shared RestTimerView / RestNextCard / RestRing), workout_screen.dart uses them; behaviour.md; CURRENT, WORK-TRACKER AO 2 · Decision D-134

### 2026-12-29 · Rest timer: countdown chalta hai jab workout timer paused ho (D-134)
- **Pehle:** workout timer Paused ho (⋯ → Pause timer, Train banner Pause, ya server par paused) to set tick karne par rest sheet 2:00 par ruka rehta tha, countdown nahi chalta tha; resume par time achanak kood jaata tha.
- **Ab:** rest apna alag timer hai (uska apna Pause button), workout pause se nahi rukta. Paused workout me set tick karo to workout timer bhi wapas chalu ho jaata hai.
- **Kyun:** Probid 29 Dec (Android): "set pura karta hoon to countdown nahi chalta".
- **Updated:** app workout_model.dart (_second, tick); behaviour.md; CURRENT, WORK-TRACKER AO · Decision D-134

### 2026-12-29 · Weekly check-in: sirf Sunday–Monday, admin option, ek hi date (D-133)
- **Pehle:** weekly kabhi bhi bhar sakte the (30 Nov rule), isliye Anish ne Wed 23 Dec ko bhara. Logs me "Sent Sun, 27 Dec" (due date) aur Forms me "Filled 23 Dec" (alag date); Forms ka "Send now" wala form khali dikhta tha; Forms me sabke liye "Every Sunday, 6:00 pm"; week number naye plan par 1 se shuru, bina kisi nishaan ke.
- **Ab:** weekly sirf apne din se bharta hai, admin ke din tak (default Sunday 12 am se Monday raat tak). Uske baad agla dikhta hai par "Opens Sun, 3 Jan" lock; server bhi mana karta hai. Settings → Weekly check-in: Opens on / From / Open for (1–3 din). Logs: "Sent Mon, 28 Dec, 9:10 am" (+ "for Sun, 27 Dec" sirf jab din alag ho), Forms aur client History bhi wahi. Send now wala form check-in se link (purane bhi migration se). Forms / Logs par client ka apna din. Week number plan ke hisaab se, Logs me "New plan from …" line.
- **Kyun:** Probid 29 Dec: "sunday ko fill kar sake and monday ka din bas… admin ko option do", "mis match na ho dates", card par "Har plan ka alag, line ke saath".
- **Updated:** backend checkins schedule / views / services / staff_logs / client_forms / client_page, activity dashboard, gym model + serializer + view (migrations gym 0008, checkins 0015); app settings_screen, cp_logs, client checkins model / screen / weekly, home_screen; tests test_weekly_window_dec29 + test_client_checkins; docs behaviour, status, CURRENT, WORK-TRACKER, api-endpoints, data-model, memory · Decision D-133

### 2026-12-27 · No ticked set: Finish sheet has only Keep going / Cancel workout (D-129)
- **Pehle:** 0 set tick par bhi bhare (grey) sets hon to exercise list + "Complete unfinished sets" aata tha, jisse 0 tick wala workout bhi save ho sakta tha.
- **Ab:** ek bhi set tick nahi to sirf *"No set is ticked yet. Tick at least one set to save this workout."* + Keep going / Cancel workout. Koi list nahi, koi Complete nahi. Save sirf tab jab client ne khud kam se kam ek set tick kiya ho.
- **Kyun:** Probid 27 Dec: "sets honge to hi finish hoga… complete unfinished set ka kya matlab, ye aana nahi chahiye".
- **Updated:** workout_screen.dart (_askFinish); boards ClientWorkout / ClientWorkoutWeb text; behaviour.md · Decision D-129

### 2026-12-27 · Finish sheet buttons even (D-129)
- **Pehle:** Finish sheet me chhote (34) aur bade buttons mix, Cancel workout bada laal block.
- **Ab:** saare buttons poori height (44 / web 40); Cancel workout safed + laal shabd + border (naya `CaBtnKind.danger`). Board me bhi.
- **Kyun:** Probid 27 Dec "ye btns ache karo design".
- **Updated:** core/widgets/client.dart (CaBtnKind.danger), workout_screen.dart; boards ClientWorkout / ClientWorkoutWeb · Decision D-129

### 2026-12-27 · Workout needs at least one ticked set; no 0 weight / 0 reps sets (D-129)
- **Pehle:** 0 sets tick karke bhi Finish → workout save ("0/10 sets"). 0 kg ya 0 reps wala set tick ho jaata tha. Finish sheet me lamba paragraph "X has no weight, so its 3 sets are not saved…".
- **Ab:** koi set tick nahi to Finish sheet: "No set is ticked yet. Tick at least one set to save this workout." + Keep going / Cancel workout (bhare hue sets hon to Complete unfinished sets bhi). Server `POST me/workouts/<id>/finish/` 0 ticked set par 400 (`sets`), "Log more sets" ke baad nahi. 0 kg (bodyweight ke alawa) / 0 reps / 0 s set tick nahi hota. Paragraph ki jagah exercise row ke neeche "No weight · not saved" / "No reps · not saved".
- **Kyun:** Probid 27 Dec: "esa nahi hona chahiye", "0 weight nahi lena chahiye", "na hi 0 reps", "ek set complete karna padega hi", "itna text kyu hai".
- **Updated:** app workout_model.dart (canTick > 0, noWeight), workout_screen.dart; backend training/views.py finish + test; boards ClientWorkout / ClientWorkoutWeb finish sheet · Decision D-129

### 2026-12-27 · Finish sheet names exercises with no weight; board has the simple finish page (D-129)
- **Pehle:** weight wale exercise me LB khaali (na pichhla, na target) ho to "Complete unfinished sets" uske sets chhod deta tha, bina bataye; finish par "11/14 sets". Board par purana finish (Workout done!, 3 tiles, Where the time went).
- **Ab:** Finish sheet: "Goblet Squat has no weight, so its 3 sets are not saved. Type the weight to count them." Board: tick, "Workout complete", ek card (Time / Volume / Sets / PRs + best sets), ek card (How hard + Note, gol quick notes) — app jaisa.
- **Kyun:** Probid 26 Dec phone test + 27 Dec "haan".
- **Updated:** workout_model.dart (`noWeight`), workout_screen.dart; design/screens ClientWorkout.dc.html, ClientWorkoutWeb.dc.html, twv.css (.cd2, .cd-sum …) · Decision D-129

### 2026-12-26 · Library video cover frames — CI fix
- **Pehle:** subah ke fix (missing video file = no frames) ke baad upload kiye video ke cover frames nahi bante the jab storage disk par nahi (in-memory / tests): CI ka `test_cover_frames_grabbed_from_an_uploaded_video` fail, develop deploy ruka.
- **Ab:** "file gone" sirf tab jab file khul hi na paaye; doosre storage me temporary copy se frames bante hain.
- **Kyun:** develop deploy (26 Dec) ka Backend tests job fail hua.
- **Updated:** backend training/frames.py

### 2026-12-26 · Train Remaining — Start as today se din chuno (D-132)
- **Pehle:** Remaining me sirf "Start as today": missed workout jo us din kiya par log nahi kiya, usi din (ya kisi aur din) log nahi ho sakta tha.
- **Ab:** "Start as ▾" dropdown: Start now, as today · Log for <us din> (khaali missed din) · Done on another day: is hafte ke aaj se pehle ke khaali din ("Log on Thursday · Counts for Wednesday"). Log workout page me "Wednesday's workout, done on Thursday". Thursday par save, Wednesday ke liye ginta (`for_date`). Ek din ek workout. Done card par "1 sets" → "1 set".
- **Kyun:** Probid 26 Dec voice note.
- **Updated:** backend training/views.py, services.py, serializers.py + tests/test_remaining_pick_day_dec26.py; app train_remaining.dart, workout_edit.dart; board ClientTrainRemaining; docs api-endpoints, status, CURRENT, WORK-TRACKER, memory · Decision D-132

### 2026-12-26 · Train phone test fixes: Log now restart, part count, Check-ins card, widgets, Dead Bug, simpler finish page (D-129)
- **Pehle:** Log now wala hissa chalte waqt app restart = logger me aaj ka poora plan. Finish par "13th workout" me wo hissa bhi gina. Aaj ka card "Continue workout · 0 of 4" dikhata jab doosre din ka workout chal raha ho. Home Check-ins card aaj ka bhejte hi gayab; Check-ins page ek send par 5–6 baar reload. Workout / Food widget "Can't load widget"; band app me widget tap Home kholta. Dead Bug finish "BW+121.25" (logger 121.3); purana adha set (55 kg, reps khaali) grey +LB ban kar "Complete unfinished sets" se har set me save. Finish page bhaari (4 card); logger me har group ke upar "STRENGTH · 1 exercise  ⠿ Reorder".
- **Ab:** restart par bhi apne bache exercises (revive `workout=<id>` + `loadNow()`). Hissa gina nahi jaata (`me/workouts?whole=1`), finish "Remaining exercises of Tue, 22 Dec done". Card par Continue nahi, Start today band. Check-ins card din bhar rehta, sirf kal wala jaata; reload debounce 400 ms. Widget `<View>` → `<FrameLayout>`, tap ke baad route post-frame. BW line logger jaisi rounding; +LB placeholder sirf reps wale pichhle set se. Finish page: chhota tick, ek card (numbers + best sets), ek card (effort + note), gol quick notes, volume fit hota hai. Group line hati: long press naam / ⋯ Reorder exercises.
- **Kyun:** Probid 24–26 Dec phone test (moto g54) aur comments.
- **Updated:** backend training/views.py (`whole=1`) + test; app train_model.dart, train_screen.dart, workout_model.dart, workout_screen.dart, checkins_model.dart, home_model.dart, home_screen.dart, main.dart; android twv_widget_workout.xml, twv_widget_food.xml · Decision D-129

### 2026-12-25 · Phone widgets: Workout widget with details, lighter dark widgets (D-125)
- **Pehle:** Workout widget sirf naam + "Strength · 6 exercises" + Start. Dark phone par widgets bahut kaale (#17181B).
- **Ab:** Workout widget by default 4×2: naam, type · ~minute, exercises · sets, pichhli baar (din · minute), 6 exercises tak sets × reps; workout chalu ho to "9 of 22 sets done" + bar, har exercise "4/4 sets" hara tick / "1/3 sets" brand colour me, aur zyada exercises = "+N more"; button Continue. Chhota (2×2) karne par purana chhota widget, ab minute aur sets ke saath. iPhone: medium size me yahi list. Dark phone par widget ka rang halka grey (#2C2E35).
- **Kyun:** Probid 25 Dec: "widget workout ka usme thoda details rakho", "itna dark black color kyu hai", done dikhao, neeche tak 6, baaki + more; board OK.
- **Updated:** design/screens/ClientWidgets.dc.html; backend activity/widget.py (ex_list, sets, sets_done, last) + test; android layout twv_widget_workout_big.xml (naya), twv_widget_workout.xml, xml/twv_widget_workout_info.xml, values-night/widget_colors.xml, widget_strings.xml, widgets/WorkoutWidget.kt; ios/LiveActivity/TwvWidgets.swift · Decision D-125.

### 2026-12-23 · Client profile Logs / Forms: naya daily form, early weekly, daily in Forms (D-131)
- **Pehle:** Logs → Daily check-ins hamesha purane default fields (Sleep, Energy, Mood, Hunger, Steps, Note) dikhata tha, naye form ke answers blank. Logs → Weekly check-ins me aaj (Wed) bheja weekly nahi dikhta tha (wo Sunday due date par save hota hai). Forms tab me daily check-in tha hi nahi.
- **Ab:** Daily table ke columns = abhi wale daily form ke sawal, unke answers; row kholo to saare answers (follow-ups bhi). Purane form ke din: same sawal / same words wale column me, aur drawer me saare answers. Weekly rows client ke apne due day se (Check-ins page jaisa), early wala turant dikhta hai. Forms me "daily" row (Recurring, Every day), sawal + "Open answers in Logs"; edit nahi (ek hi form sabke liye). Scale "4 of 10" sahi.
- **Kyun:** Probid 23 Dec video.
- **Updated:** staff_logs.py, client_forms.py, cp_logs.dart, cp_logs_detail.dart, cp_forms.dart; test test_logs_live_forms_dec23.py · Decision D-131

### 2026-12-23 · Phone test round 2 (moto g54): workout edit summary, Check-ins back, rest toast
- **Pehle:** purana workout Edit karke Finish karne par summary sirf edit ka time (1:02) aur "17th workout" dikhata tha, jaise naya workout ho. Home se Check-ins kholke back = More. Rest timer khula ho to "X done" toast Skip / Edit ke upar.
- **Ab:** edit ke baad poora time (pehle ka + edit ka) aur "Nth workout" line nahi (naam + date). Home se aaye to back = Home. Rest timer khula ho to "done" toast nahi (uska Next card wahi batata hai).
- **Kyun:** Probid 23 Dec phone test (c)–(f).
- **Updated:** workout_screen.dart, workout_model.dart, checkins_screen.dart, home_screen.dart, router.dart.

### 2026-12-23 · Phone test round (moto g54): small fixes
- **Pehle:** daily weight pill "+0.1 lb since Wed" jabki pichla weight 4 Nov ka tha; weekly check-in jaldi (Wed) bhejne par weight Sunday (future date) par save; client Check-ins / history me "1 photos".
- **Ab:** 6 din se purana weight date ke saath ("since 4 Nov"), kal ka "since yesterday"; weekly ka weight aaj ki date par (kabhi future nahi); "1 photo".
- **Kyun:** Probid 23 Dec phone test (a)–(b).
- **Updated:** checkins_daily.dart, checkins_screen.dart, checkins_history.dart, backend checkins/services.py; test test_weekly_sent_early_logs_the_weight_today_not_on_the_due_day.

### 2026-12-23 · Check-ins: kal / aaj ke alag answers, galat "required" error, steps whole number (D-130)
- **Pehle:** Aaj ka daily bhejne ke baad kal (strip ya Home se) kholne par kal ke form me aaj ke hi answers bhare aate the, aur Send karne par wahi kal par bhi save ho jaate. Daily me Stepper wale number sawal (weight ke alawa) box me pichla number / min / "0.0" dikhate the jo asli jawab nahi tha, isliye Required hone par har baar "Answer … first". Steps "8500.0" dikhta tha. Builder me sirf "Decimals" switch.
- **Ab:** Har din apne hi answers: page purana saved copy sirf khule din ke liye leta hai, aur din badle to answers us din se dobara bharta hai; offline wala check-in sirf apne din par. Daily ke number sawal khali box + grey hint + "Same as last time"; sirf type kiya number gina jaata hai. Builder: "Numbers: Whole number · Decimal allowed", Steps hamesha whole. Server whole number ko whole save karta hai, purane 8500.0 → 8500 (migration checkins 0014). Modal ko computer se phone width karne par debug assertion nahi.
- **Kyun:** Probid 23 Dec. Home nahi chhuaa.
- **Updated:** app checkins_model.dart, checkins_daily.dart, checkins_screen.dart, checkins_parts.dart, checkins_answers.dart, admin forms_common.dart, core overlays.dart; backend checkins/services.py, review.py, client_forms.py, migration 0014; tests test_checkins_dec23.py · Decision D-130.
### 2026-12-23 · Train: bache exercises baad me alag log, ? icon, Remaining sheet fix (D-129)
- **Pehle:** Workout Finish karte hi na kiye exercises ke sets delete ho jaate, Edit workout me wo dikhte hi nahi. Din ka card plan ke saare exercises dikhata tha, na kiye hue bhi. Card ki row par tap se exercise page khulta tha (pata nahi chalta). Remaining me Tuesday ka "Start as today" Monday ka workout (Upper A) dikhata tha, kyunki Tuesday par Monday wala ho chuka tha.
- **Ab:** Card par kiye hue exercises par ✓, bache hue "REMAINING · 2 EXERCISES" line ke neeche, **Log now** ke saath. Har exercise row ke aakhir me ? = exercise page. Log now se sirf bache exercises ka sheet + logger, aur ye aaj ki date par alag log banta hai (pehla log waisa hi rehta hai), History me "Remaining" tag, coach logs me "Remaining exercises" badge. Baad me card par "Done Wed", sets ginti me jud jaate hain. Edit workout me "REMAINING" line (Log now) aur "LOGGED LATER" (Edit). Ye "ek din ek workout" me nahi ginta, sirf isi hafte tak. Remaining ka Start sheet ab us din ka apna workout (Lower A). Chalta catch-up / bacha hissa app dobara khulne par apne hi exercises dikhata hai.
- **Kyun:** Probid 23 Dec voice note (Train page issues), plan OK 23 Dec.
- **Updated:** backend training/models.py (`part_of`, migration 0020), services.py, views.py, serializers.py, activity/dashboard.py; app train_model.dart, train_screen.dart, workout_screen.dart, workout_model.dart, workout_edit.dart, train_history.dart, trainer cp_logs.dart, app/router.dart, app_shell.dart; tests test_remaining_exercises_dec23.py · Decision D-129.

### 2026-12-23 · PC test round: fixes from the web test (client, trainer, admin)
- **Pehle:** lb client ke weekly check-in me "Last week, 68.6" chip kg ka number lb box me daalta tha ("−82.7 lb since last week", galat weight save hota); sawal ka "(kg)" lb client ko bhi. Daily bhejne ke baad note do baar. Workout khatam karke page chhodne par debug assertion ("widget tree was locked"). Trainer / admin ko body measurements `{'waist': 78.0}`. Trainer ki daily check-in notification client ki unit (lb) me. "1 photos".
- **Ab:** chips client ki unit me; sawal ke text ki unit bhi client ki; note ek baar; live workout notifiers agle turn par saaf; "Waist 78 cm · Hips 92 cm"; coach ko hamesha kg / cm; "1 photo".
- **Kyun:** Probid 23 Dec: "mere PC pe test karo" (web test, phone test baad me).
- **Updated:** app checkins_model.dart, checkins_weekly.dart, checkins_daily.dart, checkins_screen.dart, train/workout_model.dart; backend checkins/models.py (`measures_text`), review.py, client_forms.py, services.py; tests test_question_types_m76.py, app question_types_test.dart.

### 2026-12-23 · Rating ka reason, option ka detail sawal, Steps tag (D-128)
- **Pehle:** Follow-up sawal sirf Yes / No par the, aur client ko alag card me dikhte the. Rating (1–10) par kam number dene par reason nahi maang sakte the. Multiple choice (meditation, sunlight, paani) ke option par detail ("kitne minute", "kitne ml") nahi. Number sawal ke Progress tag me Steps nahi tha, isliye daily ka steps sawal habit se nahi bharta tha.
- **Ab:** Scale par "Ask why when the rating is low" + cut-off ("below 8"): 7 ya kam par usi sawal ke andar "Why is it below 80%?" khulta hai, required, bina bhare Send nahi. Single / multiple choice par "Ask more when an option is picked": har option ka apna sawal (optional, chahe to Required), tick karte hi usi card me khulta hai. Yes / No ke follow-up bhi ab usi card ke andar. Coach form (step wala) me follow-up usi step par. Number par Steps tag: daily me us din ke Steps habit wale steps bhare aate hain (client badal sakta hai), bhejne par wahi number Steps habit me; habit nahi to check-in me hi rehta hai aur weekly review un jawabon ka average dikhata hai. Weekly Steps sawal me hafte ka average bhara aata hai.
- **Kyun:** Probid 23 Dec: weekly check-in me rating ke saath reason, Live Activities me tick ke saath detail, aur Steps tag daily → weekly.
- **Updated:** backend checkins/serializers.py, services.py (follow_matches, steps habit), client_page.py (steps_avg), review.py (week_steps); app core/data/follow_up.dart, admin forms_common.dart, form_builder_screen.dart, checkins_model.dart, checkins_parts.dart (CkFollowUp), checkins_daily / weekly / form / answers.dart, setup_state.dart; tests test_followups_d128.py · Decision D-128.

### 2026-12-22 · Number answer bina − / +, har question type ka test aur fixes (D-127)
- **Pehle:** Weight jaise number sawal me − / + buttons the, "−0.1 kg since Sun" upar kone me. Daily form me Photo / Body measurements builder me add ho jaate the par client ko kabhi dikhte nahi the. Coach ke bheje form me weight sawal par "30.0 kg" (min) likha aata tha par wo jawab nahi tha, Next band rehta tha (− / + hatne ke baad client atak jaata). Daily me Field wala number: whole number / max digits / "5 kg to lose" nahi. Whole number field me "12.5" type ho jaata, Send par error. Goal weight ka compare "8 less than your weight" (kg nahi).
- **Ab:** Number = bada typed number, bagal me unit, neeche patli line (type karte waqt blue); koi − / + nahi. "since" ek chhoti blue pill me number ke neeche (daily aur weekly dono). Khali number me grey hint (pichla number) + "Same as last time" chip. Daily ke builder me Photo / Body measurements nahi aate; server bhi mana karta hai (builder, client ka apna form, type badal ke daily). Daily ka Field number baaki forms jaisa box. Whole number me sirf digits, max digits se zyada type nahi. Compare me weight ki unit: "8 kg to lose". Multiple choice ki "Pick up to 2" line ab ek hi baar (coach ke description me wahi likha ho to app apni line nahi dikhata).
- **Kyun:** Probid 22 Dec: weight card "ache se acha", − / + "rakho hi mat", aur saare question types bana ke test karo + screenshots.
- **Updated:** app checkins_parts.dart (CkStepper, CkInput formatters), checkins_answers.dart, checkins_daily.dart, checkins_weekly.dart, checkins_model.dart (compareLine), admin forms_common.dart + form_builder_screen.dart (`qTypesFor`); backend checkins/library.py (`check_daily_types`), serializers.py, client_forms.py; tests test_question_types_m76.py, app test/question_types_test.dart · Decision D-127.

### 2026-12-22 · Home Check-ins: kal ka baki daily check-in bhi (D-126)
- **Pehle:** Home par sirf aaj ka daily check-in (E45, 4 Nov). Kal ka nahi bheja ho to sirf Check-ins page ki strip par kal chunke bhar sakte the.
- **Ab:** Kal ka daily nahi bheja aur wo abhi khula hai (aaj raat tak), to Home ke Check-ins card me alag row "Yesterday's check-in · Open until tonight · 6 questions" + **Fill now**, aaj wali row ke upar. Tap = kal ka form. Bhejte hi row hat jaati hai. "N to fill" me bhi ginti. Client ke start din se pehle kabhi nahi. Aaj wali row pehle jaisi.
- **Kyun:** Probid 22 Dec: "home checkins me agar past (yesterday ka baki ho to show kare) fill ka".
- **Updated:** backend activity/dashboard.py (`checkin_today.yesterday`); app home_model.dart, home_screen.dart, checkins_screen.dart (`day`), router (`/checkins/daily?day=`); tests test_client_checkins.py; WORK-TRACKER E52 · Decision D-126.

### 2026-12-21 · Phone home-screen widgets: board, backend, app, Android (D-125)
- **Pehle:** Phone par koi home-screen widget nahi tha (tracker AJ 2–3 "kya dikhe tay nahi").
- **Ab:** Client ke liye 4 Android widgets: **Today** 4×2 (workout, agla meal, paani, check-in), **Water** 2×2 (ring + Log water), **Workout** 2×2 (Start / Continue workout), **Food** 4×2 (calories ring plan + off-plan, protein / carbs / fat left, agla meal, Mark as eaten). Log water = popup home screen ke upar (app nahi khulta; ml / L, − / total / +, type bhi, Cancel / Save, offline bhi). Har tap apna page kholta hai. Light / dark phone ke hisaab se, brand colour Settings → Branding se. Sign out / staff / "Keep me logged in" off = "Sign in to see your day". App khula ho to har log ke baad widget turant update; band ho to har ~30 min (widget key se). Naya board `ClientWidgets`. iPhone ke 4 widgets ka code bhi bana (SwiftUI, WorkoutLive extension me; Log water app ka sheet kholta hai) — Mac par Xcode steps aur test baaki, App Group ke liye paid Apple account chahiye.
- **Kyun:** Probid 20–21 Dec: "widgets banane hai phones ke liye", Food widget add, +250 ml ki jagah popup, board OK.
- **Updated:** design/screens/ClientWidgets.dc.html (+ canvas.json, twv-logo*.svg); backend activity/widget.py (naya: `me/widget/`, `me/widget/token/`, `me/widget/water/`), accounts WidgetToken (+ migration accounts 0005) + WidgetTokenAuthentication, common/idempotency.py (widget key); app lib/core/home_widgets/ (naya), services.dart, main.dart, router + food_screen (`/food?meal=&eat=1`), pubspec (home_widget 0.11.0), android widgets/*.kt, res (layouts, xml, colours), manifest, build.gradle (work-runtime); ios/LiveActivity/TwvWidgets.swift (naya) + WorkoutLiveBundle.swift + WorkoutLive.entitlements (naya), Runner.entitlements + Info.plist (`twvwidget`); tests test_widget_d125.py · Decision D-125.

### 2026-12-19 · My package page, food history, Home "plan starts", check-ins stop with the package (D-124)
- **Pehle:** My package sirf Profile ka lamba card (past ka sirf naam + dates, plan ke andar kya tha nahi). Food history: "Other food" me meal ke foods dobara, jis din log nahi kiya wo din gayab (plan khatam hone par sab days gayab), kcal 0 dikhta. Home: plan baad me start hona ho to bhi "Plan not assigned yet". Coach ne check-in ON kiya ho to package khatam hone ke baad bhi check-in jaata.
- **Ab:** Naya `/package` page: Current / Upcoming / Past; package detail; workout aur meal plan week by week (har week kya badla, Done / Missed, sets, meals logged). Upcoming package ke plans client ko hamesha dikhte hain (koi switch nahi). Har exercise tap = exercise page; done din par "What you did" (har exercise ke sets). Train / Food par bhi "Your plan starts …". Admin Up next / Past packages cards naye (icon, plans, Week by week). Past packages hamesha dikhte hain. Staff ko wahi pages "Week by week" drawer me. Food history us din ke plan se, khali din "Nothing logged" bina numbers. Home "Your plan starts Mon 21 Dec" + My package button. Check-in sirf plan chalte waqt; agla plan start hote hi apne aap.
- **Kyun:** Probid 19 Dec (video + list, aur plan doc par jawab).
- **Updated:** backend packages/detail.py (naya), packages views/urls/serializers, training views (plan_starts), activity dashboard (plan_starts), nutrition MealPlanWeek (+ migration nutrition 0013), nutrition services (plan_on), checkins/progress.py, clients/toggles.py, activity/dashboard.py, common/reflect.py, notifications/reminders.py; app client/package/package_pages.dart (naya), router, more_package.dart, more_screen.dart, home_screen.dart, food_history.dart, train_history.dart, trainer cp_package.dart, cp_toggles.dart; tests test_food_history_dec19.py, test_my_package_dec19.py, test_client_toggles_m72.py; WORK-TRACKER AK · Decision D-124.

### 2026-12-18 · iPhone workout Live Activity (D-123)
- **Pehle:** iPhone par workout chalte waqt lock screen par kuch nahi (Live Activity parked thi). Sirf Android ongoing notification.
- **Ab:** iPhone lock screen + Dynamic Island par exercise, set line, workout clock, rest countdown + bar; Complete set, Pause / Resume, Skip rest timer, +30 sec (iOS 17+); tap = logger; Finish / Cancel par hat jaata hai. Brand colour. Push ki zarurat nahi. Tracker me naya section AJ: Live Activity + Android aur iPhone home-screen widgets (⬜).
- **Kyun:** Probid 18 Dec: "ios live activity ka karenge abhi aaj", widgets tracker me add.
- **Updated:** lib/core/live/ios_live.dart (naya), live_notice_io.dart, live_notice.dart; ios/Runner/LiveActivityPlugin.swift, AppDelegate.swift, Info.plist, project.pbxproj; ios/LiveActivity/* (naya); test/ios_live_test.dart; WORK-TRACKER AJ · Decision D-123. Widget extension target Mac par Xcode se banana baaki (D-123 steps).

### 2026-12-15 · Client My activity sheet: what was done, clearly
- **Pehle:** Row tap par sheet me sirf key-value list.
- **Ab:** Upar kind icon + ek line me summary (jaise "45 min · 5 of 6 exercises"), neeche "Details" list (har exercise ke sets, foods, calories, weight change, reply status). Koi page nahi khulta.
- **Kyun:** Probid 15 Dec: sheet me achhe se dikhe ki kya kiya.
- **Updated:** client/more/more_sheets.dart (showActivitySheet); WORK-TRACKER X8. PC par analyze + 390/1280 check baaki.

### 2026-12-15 · My activity (trainer / admin): row tap opens the detail
- **Pehle:** My activity (staff, My profile) ki row par tap karne se kuch nahi hota tha.
- **Ab:** Row tap = wahi detail drawer jo Activity log me khulta hai (kya hua, numbers, before → now, note, View client). Login row par chhota sheet (device + time). Server ab row me `client`, `client_name`, `actor_label` bhi bhejta hai.
- **Kyun:** Probid 15 Dec: activity par click karte hain to achha detail dikhna chahiye.
- **Updated:** trainer/me/me_tabs.dart, trainers/me.py; WORK-TRACKER X7
- **Check baaki:** cloud me Flutter/Django nahi, analyze + tests + 390/1280 check PC par.

### 2026-12-15 · Help & support: "Contact Management" wording
- **Pehle:** Help & support me "Contact to the Management" (sheet row, toast, login "Need help?" sheet) aur "Contact the management" (More row sub-line).
- **Ab:** Sab jagah "Contact Management". Sirf text badla, kaam wahi.
- **Kyun:** Probid 15 Dec: "Contact Management karna hai".
- **Updated:** more_sheets.dart, more_screen.dart, auth/sheets.dart; WORK-TRACKER section X item 6

### 2026-12-15 · Client profile: past package builder me khulta hai
- **Pehle:** Past packages ki row tap par "Package details" modal.
- **Ab:** Usi Package tab me builder khulta hai, pehle sirf dekhne ke liye: title "naam · ended date", saare fields locked, "Plans in this package" (workout · weeks, meal plan, supplements, habits) aur "Plan changes" (was → now, date · kisne). Upar Edit button; Edit ke baad Cancel + Save changes, sirf record fields (name, price, service type, amount paid, payment date, note) badalte hain. Phone par wahi buttons neeche.
- **Kyun:** Probid 15 Dec: "modal kyu, builder aana chahiye… pehle show kare is package me ye tha, ye changes the, edit btn click kare tab".
- **Updated:** cp_package.dart (showPackageRecord modal hataya); test_packages_n.py::test_past_package_record_edit_from_the_builder

### 2026-12-15 · Activity: automation lines (AI)
- **Pehle:** Dashboard Recent activity me ek automation ke liye 5 baar "turned on an automation de" (har Save and keep on par); drawer me sirf ek line.
- **Ab:** Automation lines sirf Activity log me; asli on/off par hi ek line (turn off bhi); naam quotes me; drawer me Automation section (status, kab jaati hai, kisko, channels, title, message).
- **Updated:** automations/views.py, activity/dashboard.py, activity/detail.py (automation_when, _automation), admin_dashboard_model.dart; tests test_activity_automation_d123

### 2026-12-15 · CI: ek file ci.yml, backend / frontend alag, PR se deploy (D-122)
- **Pehle:** `deploy-develop.yml`: develop par har push par saare tests + sab kuch dobara deploy; deploy working ko seedha develop par push karke (koi PR / merge commit nahi, graph me ek hi line).
- **Ab:** `ci.yml`: PR par sirf checks; develop par push par checks, phir sirf jo badla wahi live (Deploy backend / Deploy frontend alag jobs). Backend deploy ke baad worker + beat chal rahe hain ye bhi check. Deploy working → develop PR + merge commit se.
- **Kyun:** Probid 15 Dec: "merge kese kar rahe ho, pata to chale", "frontend, backend devide karo", "ci.yml rakh do".
- **Updated:** .github/workflows/ci.yml (naya), deploy-develop.yml hataya, .github/scripts/ssh-key.sh + health.sh, deploy/README.md, HANDOFF.md · Decision D-122

### 2026-12-14 · Notification me picture
- **Pehle:** Template / automation ki picture sirf email me jaati thi.
- **Ab:** Notifications list (client More → Notifications, Home sheet, staff Notifications) me text ke neeche picture ka preview; picture ya row tap par full screen (zoom). Phone push me badi picture (Android pull-down, iPhone, browser). Editor: "Optional · in the email, push and in-app".
- **Kyun:** Probid 14 Dec: "agar notification me image ho to vo kese dikhe".
- **15 Dec:** Probid: abhi add nahi karna, code me rakho. Switch OFF: `NOTIFICATION_PICTURES` (server, default False) + `kNoticePictures` (app). Picture abhi sirf email me.
- **Updated:** API `image_url` (notifications list, live socket row, me/home notices); providers.send_push(image=); app NoticePicture (media.dart); test_notice_picture

### 2026-12-14 · Automation time par, notification tap, workout reminder (D-121 follow-up)
- **Pehle:** 5:43 ki automation 5:45 par aati thi (check har 5 min). Client Notifications me automation message tap karne par neeche sheet + "Mark as unread" khulti thi. Live log me workout reminder crash ho raha tha (Reminders save na kiye client par).
- **Ab:** Check har minute (slow scans abhi bhi 15 min). Tap par sirf read hota hai, sheet nahi (pura text row me hi hai). Workout reminder default 7:00 time sahi padhta hai. `{{first_name}` (ek bracket kam) bhi naam se bhar jaata hai.
- **Updated:** settings/base.py (automations-poll har minute), automations/engine.py, notifications/reminders.py (`_clock`), client more_screen/more_sheets; tests test_automation_schedule_d121 (+1), test_workout_reminder_default_time + test_render_braces (naye); rendering.py, emails_common.dart emFill

### 2026-12-14 · Automation time par na aana (D-121)
- **Pehle:** Same automation ka time usi din badla (2:09 → 2:10) to dobara nahi jaata tha; poll late ho to message chhoot jata tha.
- **Ab:** Time badle to naye time par phir jaata hai; set time ke 1 ghante ke andar koi bhi poll bhej deta hai (ek hi baar).
- **Kyun:** Vimal ke video me "Hello" 2:10 par Riya ko nahi aaya (Probid, 14 Dec, Bug 8).
- **Updated:** backend automations/engine.py; tests test_automation_schedule_d121 (+ 2 date-wale tests steady) · Decision D-121
- **Aur (same din):** Kisi bhi list se editor kholo, save karo, wapas aao: list ab naye data ke saath dobara load hoti hai (pehle purana dikhta tha). `ReloadOnReturn` router me, sab pages par.
- **Deploy (14 Dec):** test_meal_plans assign test Monday ko fail hota tha (seed plan aaj bana, kuch log nahi → Undo jaisa delete). Test me plan 7 din purana kiya. Develop par live.
- **Live fix (14 Dec):** worker + beat live par crash ho rahe the (`No module named packaging`, kombu 5.7). requirements.txt me `packaging` add kiya. Isi wajah se scheduled automation aur reminders nahi ja rahe the.

### 2026-12-13 · Settings, "gym" word, Activity log (D-120)
- **Pehle:** Admin ki apni theme My profile me; Branding me logo ki jagah initials; "Gym profile", "Gym hours" jaise words; Regional card bada, Business profile ke neeche; Roles me Open buttons card ke neeche; grey box me text. Activity log patla (980), Export, Show more, grey chhoti line, detail me When / By / From tiles.
- **Ab:** Branding me Default theme ke bagal "Your appearance"; TWV logo dikhta hai; app me kahin "gym" nahi (Business / coaching team / in person / master templates); Regional chhota, Privacy & terms ke neeche; Roles buttons title ke right, cards same height; grey box hataye. Activity log baaki pages jitna chauda, page numbers, Export nahi, har row saaf line (pehle → baad, workout sets / time / volume), drawer me ek saaf sentence. Dashboard Recent activity: tooltip sirf cut text par, tap par drawer. Edit my details me placeholders.
- **Kyun:** Probid ke comments, 13 Dec.
- **Updated:** app settings, activity, dashboards, me_overview / me_edit, ~30 text files; backend activity (detail, serializers, views, trainer_home), gym/views, training/services, messages; tests test_activity_d120 · Decision D-120

### 2026-12-13 · D-119 live deploy + purana test theek
- **Pehle:** D-119 (branding sync, automation time / recipients, email design, Pick people) sirf `working` par. `test_missed_workout_and_plan_end` kuch dino par fail hota tha.
- **Ab:** `working` → `develop` merge (Probid ka "deploy me daal do", 13 Dec), live par. Migrations accounts 0004, automations 0004 + 0005, notifications 0009 api start par apne aap chalti hain. Automation poll ab har 5 min (beat). Test: seed ka us din wala session bhi hata diya (session = training gina jata tha, isliye notice nahi banta tha).
- **Kyun:** Probid ne deploy bola; CI tests deploy se pehle chalte hain.
- **Updated:** backend tests/test_coach_notices.py · docs CURRENT, WORK-TRACKER AF, D-119, memory · Decision D-119

### 2026-12-12 · Email ka naya simple design, Pick people rows chhoti (D-119)
- **Pehle:** Email me card ke upar "Train With Vimal", upar rangeen border, coach wali heading row. Pick people rows 54 px.
- **Ab:** Sirf white card: subject, text, picture (sirf agar admin ne lagayi), button, "Stay strong," + coach photo / naam / role (sirf "Head coach", "Online" nahi). Neeche logo aur gym naam ek line me, Instagram / YouTube / Website icon tiles ke saath naam (website par gym ka naam; PNG `app/web/email/`), "If the button does not open, use this link" ek chhoti line. Rows 44 px.
- **Kyun:** Probid ke comments, 12 Dec raat.
- **Updated:** backend notifications/email_html.py, tests test_d119 · app emails_common (EmMail), automation_simple_screen · Decision D-119

### 2026-12-12 · Email coach jaisa + picture, Pick people card (D-119)
- **Pehle:** Email me upar rangeen patti, picture ka option nahi. Pick people list ki rows kinare se chipki hui.
- **Ab:** Email simple: logo + naam, white card par brand colour ki patli line, Coach Vimal ki photo / naam, subject, picture (optional), text, button, "Stay strong, Vimal". Template aur automation me "Add a picture". Pick people card me filter (All / Trainers / Clients), Select all, padded rows.
- **Kyun:** Probid ke comments, 12 Dec shaam.
- **Updated:** backend notifications (images.py, model + migration 0009, serializers, views `message-images/`, services, tasks, providers, email_html), automations (model + migration 0005, views, engine); tests test_d119 · app emails_common (EmMail, EmPicture), emails_editor, automation_simple_screen · Decision D-119

### 2026-12-12 · Branded email template, dark toast fix, Pick people right side (D-119)
- **Pehle:** Email simple sa tha (logo + naam, text). Preview me sirf text. Dark theme me toast ka title dikhta nahi tha, kuch boxes peele-brown se. Automation me Pick people list Who gets it ke andar.
- **Ab:** Email me brand colour header (logo, naam, tagline), button, "Stay strong, Coach Vimal", neeche links + address; preview bilkul waisa. Dark me toast text white, footer / boxes neutral grey. Desktop par Pick people list right side In plain words ke neeche.
- **Kyun:** Probid ke screenshot comments, 12 Dec.
- **Updated:** backend notifications/email_html; test_d119 · app emails_common (EmMail, emFill), core overlays toast, theme colors (dark greys), cp_history_chart, automation_simple_screen · Decision D-119

### 2026-12-12 · Branding sab apps me turant, automation time / template / recipients (D-119)
- **Pehle:** Brand colour app sirf start hote waqt leta tha (phone background me rehta to purana colour). Default theme sirf naye client par lagta tha. Automation time 10:15 / 10:35 save hota par :00 / :30 dikhta, aur 15 min ke gap par chalta. Automation me saved template chunne ka option nahi. Template me har channel ka text alag-alag likhna padta. Recipients sirf clients. {{gym_name}} fixed app naam.
- **Ab:** Apply / Reset par sab khule apps (client, trainer, admin; phone, web) turant naya colour + default theme (realtime `branding`), app wapas khulne par bhi check. Jisne apna theme nahi chuna wo Default theme dekhta hai (`User.theme_set`). Time exact minute, 5 min ke andar bhejta hai. New automation me "Use a saved message". Template editor me "Same text on every channel". Who gets it: All trainers, Clients and trainers, Pick people (trainers bhi), sirf Every day / Every week / On a date par. {{gym_name}} = Gym profile naam.
- **Kyun:** Probid 12 Dec (Vimal ka video).
- **Updated:** backend accounts (model, migration 0004, serializers, views), gym/views, notifications (consumers, realtime, rendering), automations (engine, models, views, migration 0004), settings base (poll */5); tests test_d119_branding_automation.py, test_automation_simple.py, test_automations_builder.py · app app_theme, admin/settings, admin/automations (simple screen, common), admin/emails/emails_editor, cp_content_drawers `drEveryone` · Decision D-119

### 2026-12-11 · Coach: aage ke week me swap, toggle par confirmation, water ml / L (D-118)
- **Pehle:** Coach sirf isi week ke do din swap kar sakta tha; sheet me bas "Pick two days" likha tha. "What client sees" toggle turant save hota tha aur naye client par plan ke hisaab se on rehta tha. Water target sirf ml me. Import from a plan me sirf library ke plan. This week card load hote waqt khali.
- **Ab:** Swap days me ‹ › se is week ya aage ka week (8 week tak); upar do box "First day" aur "Swap with" me abhi kya hai aur swap ke baad kya hoga. Toggle badalne se pehle confirmation; naye client par Daily aur Weekly check-in OFF (purane client waise hi). Water target me ml / L. Import list me pehle "This client's plans", phir Library (archived bhi). This week card me loading skeleton aur "Try again".
- **Kyun:** Probid 11 Dec.
- **Updated:** backend training/swaps (`WEEKS_AHEAD`, `week_in_reach`), training/views (`?week=`), clients/services `create_client`, clients/toggles; tests test_day_swaps_q3.py, test_client_toggles_m72.py · app client/train/swap_sheet, trainer/client_profile cp_plans, cp_toggles, cp_week_card, library/programs/builder_sheets · Decision D-118

### 2026-12-11 · Report a problem: errors, note, photo, mail to admin (D-117)
- **Pehle:** Report sirf Help & about sheet ke andar tha (category pills + text). Not saved sheet me sirf Retry tha. Admin ko chhota mail jata tha.
- **Ab:** Not saved sheet me "Report this": sirf wahi errors list me, optional note, "Add a photo". More me alag row "Report a problem" (category sada radio rows, pill nahi). Admin ko bell + detail wala email (client, errors, note, page, version, photo link) uske login email par.
- **Kyun:** Probid 11 Dec.
- **Updated:** backend accounts models (`ProblemReport.errors`, category `error`, migration 0003), clients/views `MyProblemReportView`; tests test_client_more.py · app client/more/report_sheet (new), more_sheets, more_screen, core/widgets/sync_bar · Decision D-117

### 2026-12-11 · Message grey box me nahi; rest day violet; card shadow se (D-117)
- **Pehle:** Rest day, Missed, Session aur coach note grey / blue box me the; rest day card ka head grey; Train ke din wale card par border; client page ka ground halka grey.
- **Ab:** Message = gol icon + bold line + halki line (`CardLine`, `RestNote`), koi box nahi. Rest day head halka violet (`AppColors.heroRest`). Train Layout 1 ka din card aur Layout 2 ka khula din: sirf shadow, border nahi (D-115 ka brand border hata). Coach note phone par usi card ke andar sabse neeche, web par alag card. Client pages ka ground white.
- **Kyun:** Probid 10 aur 11 Dec: "ese msg ko gray me mat rakho", "sirf shadow", "usi card ke andar, sabse neeche", "white wala accha hai".
- **Updated:** app core/widgets/rest_note (new), core/theme/colors (`heroRest`, `caBg`), core/widgets/week_dial, client/home/home_screen, client/train/train_screen · Decision D-117
### 2026-12-11 · Client app and sign-in pages — white page background everywhere
- **Pehle:** Client app ke phone pages aur login / signup / setup pages halke grey (`#F5F5F3`) par the; web client `#FAFAF8` par.
- **Ab:** `caBg` aur `caWebBg` dono white. Sign-in frame (`AuthFrame`) ka phone page bhi white; signup ka password rules box aur invite ka "How it works" box bhi white, line ke saath. Cards apni border se alag dikhte hain; andar ke grey box (hints, rest day note) waise hi. Dark theme nahi badla.
- **Kyun:** Probid 11 Dec (signup screenshot par): "is form me bhi white karo… sab apne pages me aisa hi karna hai".
- **Updated:** app/lib/core/theme/colors.dart, app/lib/features/auth/auth_frame.dart, docs/design.md

### 2026-12-11 · Store readiness part 2 — 18+ at sign-up, themed icon, iOS privacy manifest (D-111)
- **Pehle:** Signup par umar ki koi baat nahi thi, Android ka themed icon nahi tha, iOS me privacy manifest nahi tha.
- **Ab:** Agree line "I am 18 or older and agree to…", Terms me 18+ line, monochrome launcher icon, `PrivacyInfo.xcprivacy` Runner target me, remote-notification background mode, digits-only field par number pad.
- **Kyun:** Probid 11 Dec: "pura karo, baaki kyun hai"; iPad + iPhone dono, iOS test baad me.
- **Updated:** account_widgets.dart, input_rules.dart, input.dart, gym/legal.py, res/drawable/ic_launcher_monochrome.xml, mipmap-anydpi-v26/ic_launcher.xml, ios/Runner/{PrivacyInfo.xcprivacy,Runner.entitlements,Info.plist}, project.pbxproj · Decision D-111

### 2026-12-10 · Home: scroll par app bar, bada illustration, no plan card
- **Pehle:** Home ka blue hero scroll ke saath upar chala jata tha; illustration chhota; bina plan wale din par grey box me ek line.
- **Ab:** Upar scroll karne par blue hero ek app bar ban jata hai (naam, date, bell) jo upar ruka rehta hai; neeche aane par pehle jaisa. Illustration bada. Bina plan: grey nahi, gol calendar ke saath "Starts <din>" ya "Your plan is on its way".
- **Kyun:** Probid 10 Dec.
- **Updated:** app client/home/home_screen (`_heroBar`, `_phoneScroll`), core/widgets/week_dial, client/train/train_screen · D-115, D-116

### 2026-12-10 · My profile: Appearance Overview tab me, "System"
- **Pehle:** Admin / trainer My profile me Appearance card Account tab me tha; teesra option "Like my phone" tha.
- **Ab:** Appearance card Overview tab me (right side, sabse upar). Option ka naam "System" (client aur staff More me bhi). Saved value `system` hi hai, backend same.
- **Kyun:** Probid 10 Dec.
- **Updated:** app trainer/me/me_overview (`MeAppearanceCard`), me_account, trainer/more, client/more labels

### 2026-12-10 · Week strip dial jaisi: card nahi, kinare tak (D-116)
- **Pehle:** Home, Food aur Train ki week strip ek white card me thi, border aur left right margin ke saath.
- **Ab:** Phone par strip card nahi hai: kinare se kinare tak, chuna hua din kaale gol me, left aur right kinare halke dhundle (fade). Horizontal hi hai; Food aur Train me pichhla hafta swipe se. Home par strip hero ke theek neeche. Web same.
- **Kyun:** Probid 10 Dec: "card ki tarah mat rakhna, left right border aur margin hatao, dial jaisa, end me blur".
- **Updated:** app core/widgets/week_dial.dart (new), home_screen, food_screen, train_screen · Decision D-116

### 2026-12-09 · Phone Train page as a week list (D-115)
- **Pehle:** Phone par week strip, din ka card, coach note card aur exercise blocks alag alag the.
- **Ab:** Phone par "This week · N of M done" line + har date ki ek row (Done / Missed + Start as today / Done on Wed / Rest days). Din par tap karo to uska card wahi khulta hai (white card, blue border; exercises, coach note, buttons), aaram se khulta hai aur page us par aa jata hai. Rate ek simple line. Purana layout code me hai (`_weekListLayout` switch). Web same. Rows aur khula card kinare se kinare tak, bina left right margin (`_weekListEdge` switch). History ke paas ⋮ se Layout 1 (purana) / Layout 2 (naya), sirf us phone me save. Card ka main button chhota, right me. Din badalne par purana card row banta hai aur naya saath me khulta hai (animation). "Log for <day>" hata.
- **Kyun:** Probid 9 Dec: naye design me se B chuna; black card nahi, rate card jaisa nahi, smooth scroll, purana layout rakhna.
- **Updated:** backend training services (`week_status` day fields) / views (`me/train/` `this_week`); tests test_catch_up_dec9.py · app train_model (`WeekRow`), train_screen · Decision D-115

### 2026-12-09 · Flexible week, Remaining page, admin "This week" (D-114)
- **Pehle:** Sirf chhoote (pichhle) din ka workout aaj ho sakta tha; aage ke din ka nahi. Swap day button tha. Admin ko pata nahi chalta tha kaunsa workout kis din hua aur kya baaki hai.
- **Ab:** Is hafte ka koi bhi workout (peeche ya aage) aaj "Start as today". Ek din ek workout. Complete karne par hi: aaj ke card par wahi workout done, aaj ka apna Remaining me, us din ka card khali + "Wednesday ko kiya". Train par Remaining page (History ke paas). Swap day client se hata. Admin / coach: Package → Workout me "This week" (har date par kya hua, Remaining, Moved, ‹ › se pichhle hafte "Not done"); Logs me "For Thu". Aaj ke done card par ek hi "Edit workout" (logger). Moved din par na tick, na Edit.
- **Kyun:** Probid 9 Dec (Vimal se baat karke): "flexible rakhna hai, ekdam flexible", admin ko bhi exact pata chale.
- **Updated:** backend training services (`remaining_workouts`, `week_status`, `worked_on`) / views (`MyRemainingView`, `ClientWeekView`, MyTrainView, `_catch_up_date`) / urls, notifications reminders; tests test_catch_up_dec9.py · app train_model, train_screen, train_remaining.dart (new), router, trainer cp_week_card.dart (new), cp_plans, cp_logs · Decision D-114

### 2026-12-09 · Missed workout done later logs on the real day, Swap day button, Contact to the Management (D-113)
- **Pehle:** Monday ka workout Tuesday ko karna ho to sirf "Log this workout" tha, jo Monday ki date par log hota tha. Swap day ⋯ menu ke andar chhupa tha. Help me "contact the gym" / "Gym front desk" likha tha.
- **Ab:** Is hafte ka chhoota din (aaj se pehle): "Start today" se aaj karo, log aaj ki date par, Monday done gina jaata hai (strip, adherence, reminders, coach review). Rest day nahi khiskta, pichhla hafta nahi. "Log for Mon" bhi hai. Aaj ke card par "Today you did Tuesday's workout". Doosre din ke card par progress bar nahi (kam clutter). Swap day button aaj ke card par Start workout ke saath. "Contact to the Management" / "the management".
- **Kyun:** Vimal (9 Dec), Probid ke jawab: rest nahi khiskega, purana log rahe, sirf is hafte.
- **Updated:** backend training models / migration 0019 / services (`done_days`, `catch_up_window`) / views / serializers, activity trainer_home, checkins review / client_page / progress, clients metrics, notifications reminders, automations engine; tests test_catch_up_dec9.py · app train_model, train_screen, workout_model, workout_screen, router, app_shell, client more sheets / screen, auth sheets / join · Decision D-113

### 2026-12-07 · Data fresh everywhere, offline badge, not-saved Retry, food Replace, no meal lock, splash (D-112)
- **Pehle:** Offline ya cache se khule Food page par "Ate this" chupchap fail hota tha (toast "logged" bolta tha, server tak kuch nahi gaya). Outbox ek atke 5xx write par hamesha rukta tha, baaki writes bhi ruk jaate the; refresh se bhi update nahi hota tha. Home ek load chalte waqt aaya reload chhod deta tha. Meal "Opens at 4:30 pm" se pehle log nahi hota tha. "Had something else" alag se skip bhejta tha. App khulte hi page achanak aata tha.
- **Ab:** cache copy changeable; outbox 4 try ke baad "not saved" (Retry / Discard bar + toast + phone notification), queue kabhi nahi rukti; "Saved offline · N changes (today, yesterday)" bar aur meal / food par "Saved offline" badge, net aate hi sync; har write / server event / app front par Home, Food, Progress, Habits, Check-ins, Train, More reload; client ka log coach / admin ki screen par live (`client_changed`). Meal lock hata. "Replace with another food": purana food skip + naya add ek hi save me. Start splash: logo + loading ring + text, phir fade.
- **Kyun:** Probid 7 Dec: "state achhe se manage ho, log kiya to har jagah turant dikhe, fail ho to notification aur retry, offline badge, smooth splash".
- **Updated:** backend apps/common/reflect.py, middleware.py, apps/nutrition/services.py, views.py, serializers.py, activity/dashboard.py, settings; tests test_live_sync_dec7.py, test_food_phase3.py · app core/offline/outbox.dart, cache.dart, core/live/fresh.dart, core/widgets/sync_bar.dart, start_splash.dart, loader.dart, api_client.dart, app_shell.dart, app.dart, services.dart, router.dart, client food / home / progress / habits / checkins / train / more models and food screens · Decision D-112

### 2026-10-15 · Responsive — tablet never gets the phone layout; Log out
- **Pehle:** Login / account pages 1000 px se chhoti width par phone layout dikhate the, isliye tablet aur chhoti browser window me mobile screen khulti thi. Login ke baad Log out ka koi button nahi tha.
- **Ab:** Phone layout sirf 600 se kam par. 600–899 par web layout (logo upar, page white card me). 900 se upar side panel page ke saath, window ke saath chhota-bada hota hai (360–520), chhoti height par picture chhoti. Settings (admin), My profile (trainer), My account (client) par Log out button, board ka "Log out?" confirm ke saath.
- **Kyun:** Gautam: mobile wala sirf mobile screen par; tablet aur web acche se aaye, window resize par bhi.
- **Updated:** app/lib/features/auth/auth_frame.dart, account_widgets.dart, permissions_screen.dart, app/lib/app/router.dart, docs/memory/README.md · Decision D-11

### 2026-12-06 · Store readiness — permissions, signing, account deletion, native feel (D-111)
- **Pehle:** Android poori gallery ki permission maangta tha, release build debug key se sign hota tha, account delete sirf client ke liye aur sirf app ke andar tha, iPhone par back swipe nahi tha, phone ki font size par koi limit nahi thi.
- **Ab:** `READ_MEDIA_IMAGES` hata (system photo picker), `key.properties` se release signing, public `/legal/delete-account` page, trainer "Ask to delete my account" (owner ko notice), Android predictive back on, iPhone par Cupertino page (edge swipe), text scale 1.3x tak, switch aur tab par haptic, Info.plist me encryption flag + portrait.
- **Kyun:** Probid 6 Dec: Play Store / App Store ke rules check karke jo abhi ho sake wo karo.
- **Updated:** AndroidManifest.xml, android/app/build.gradle.kts, ios/Runner/Info.plist, app/lib/app/{router,app}.dart, legal_screen.dart, me_account.dart, permissions_screen.dart, input.dart, app_shell.dart, about_screen.dart, backend accounts/views.py + test · Decision D-111

### 2026-12-06 · Privacy / Terms pages — plain white page, no card
- **Pehle:** Web par Privacy policy / Terms of use ka text ek bordered white card me tha, page grey.
- **Ab:** Card hata diya; page aur phone ka top bar white, text seedha page par (web + phone).
- **Kyun:** Probid 6 Dec (screenshot comment): "ye card me na ho, background white rakho".
- **Updated:** app/lib/features/client/more/legal_screen.dart

## 2026-12-05 (40) · Live changes, choice pills, rest box everywhere
- **Pehle:** Coach / admin ka plan ya form change client ko app dobara kholne par dikhta tha; choice sawal (5 se kam ya lambe options) radio list ban jaate the; web aur Edit page par rest ka panel; onboarding summary me sirf "3 photos".
- **Ab:** Change turant client app (Train, Home, Food, Habits, Check-ins, More) aur doosre staff ke client profile me reload; choice options pills ki grid; rest line hi time box (keyboard); summary me teeno photo.
- **Kyun:** Probid 5 Dec raat (6, 7, 4, 80). Home comparison aur GIFs list se hataye.
- **Updated:** backend apps/common/reflect.py (new), middleware, apps.py, tests/test_reflect_80.py; app checkins_parts, logger_menus (RestTimeBox), workout_edit, workout_screen, done_screen, client models, cp_model · Decision D-110

## 2026-12-05 (39) · Strong jaisa rest box, long press reorder, check-in page saaf
- **Pehle:** Rest line tap = panel (stepper + buttons); Reorder = drag list; sets reorder; tall NEXT; ADD EXERCISES last exercise se chipka; check-in page par Newer / Older aur card box.
- **Ab:** Rest line hi time box, keypad se time; exercise naam long press → naam ki list, upar-neeche, chhodo = save; sets reorder nahi; NEXT ek key jitna; ADD EXERCISES bottom me; check-in jawab flat list.
- **Kyun:** Probid ke screenshot comments + Strong screenshots (5 Dec shaam).
- **Updated:** workout_screen.dart, workout_model.dart (moveSet hataya), checkins_screen / checkins_history · Decision D-109

## 2026-12-05 (38) · 5 Dec list: logger without sheets, this-week edit, history pages, legal pages, package automations
- **Pehle:** Rest timer, reorder sheet me khulte the; keypad me + / − aur RPE; edit sirf aaj + kal; All history me
  sab sheet me; Privacy / Terms sheet me aur fixed text; theme Units sheet ke andar; sleep pills poori width; question
  card ke upar right me chuna hua jawab; automation me package wale trigger chhupe the.
- **Ab:** Rest panel set ke neeche inline; drag se reorder (exercises + sets); keypad bina + / − / RPE, tap = cursor
  end, double tap = select all, naya backspace; is hafte ka koi bhi din edit / log (Monday ko sirf Sunday), set par
  "Added <din>"; All history se workout / meals / check-in poore page; Privacy + Terms page, admin Settings se edit;
  theme More page par (client, trainer, admin); sleep grid, card header me sirf Required / Optional; exercise form me
  GIF + Credit; Settings se Week starts on hataya; automation me Package starts / Package ends.
- **Kyun:** Probid 5 Dec list (1–8) + "baki kaam bache vo bhi karo".
- **Updated:** app logger (workout_screen, workout_edit, logger_menus, workout_model), train_model / history,
  progress_pages, checkins_history (CheckinDetailScreen), legal.dart, legal_screen, settings_legal, More screens,
  automations_common; backend training (logged_on, edit window), gym LegalView, automations engine; tests ·
  Decision D-109 · **Deploy: migrate training 0018, gym 0006, automations 0003.**

## 2026-12-02 (37) · Account delete: admin ke 2 options + 14 din baad apne aap
- **Pehle:** Client Delete account dabata tha, coach / admin ko notice jaata tha, par 14 din baad kuch delete nahi hota
  tha aur admin ke paas koi button nahi tha.
- **Ab:** Clients list me "Deleting", profile par bar (coach sirf dekhta hai). Admin: Keep account (client ko notice)
  ya Delete now (naam type karke). Roz 03:30 job 14 din purani request wale accounts delete karta hai. Activity log me
  naam + payments bachte hain. Client ko app khulne par "Cancel deletion" popup.
- **Kyun:** Probid 2 Dec (plan OK).
- **Updated:** backend apps/clients/deletion.py (new), views (erase / keep), serializers (badge deleting, deletes_on),
  accounts DeleteAccountView, settings beat; app cp_deletion.dart (new), cp_screen, clients_screen, client home;
  tests/test_account_deletion_d108.py · Decision D-108

## 2026-12-02 (36) · Client dark theme + brand colour (Theme part 1)
- **Pehle:** App sirf light tha. Admin Branding ka colour aur Default theme save hote the par app use nahi karta tha.
- **Ab:** Client: More → Units & preferences → Appearance (Light / Dark / Like my phone), Save par pura app turant
  badalta hai. Log in / join / forgot / intro phone ki setting follow karte hain; dark me pictures ke white hisse
  dark grey, logo white letters wala. Brand colour ek hi: admin Branding → Apply, client aur coach / admin dono me
  (buttons, links, tabs, bars, Home hero). Coach / admin ka dark mode part 2 me.
  Fix: dark par switch ke baad page title (Food, Progress …) nahi dikhta tha (style ek baar cache hota tha). More →
  trainer Details sheet se "Your plan" (Training days, Program, Meal plan, Plan ends) hataya (Probid).
  Part 2: coach / admin My profile → Account → Appearance (Light / Dark / Like my phone); sab coach / admin screens
  dark me theek (week pills, chips, calendar, switches; QR black on white).
- **Kyun:** Probid 2 Dec ("dono me ek hi color", "phone ki setting but ache se dikhe", "ok start kro").
- **Updated:** app core/theme/colors.dart (light + dark palettes, Brand), app/app_theme.dart (new), app.dart, main.dart,
  theme.dart, text.dart (getters), core/widgets/ill.dart (new), button / client / badge / tabs / media widgets,
  client more_sheets + more_screen (Appearance), admin settings_screen (Apply / Reset set the colour), ~150 files
  without `const` on colours; backend tests/test_theme_d107.py; docs CURRENT, status, WORK-TRACKER 20, memory ·
  Decision D-107

## 2026-12-02 (35) · Book session on the client profile; client web pages same width
- **Pehle:** Session sirf Calendar se ban sakta tha. Client ke web pages alag alag width me the: kuch 1080 left side,
  kuch 760 beech me, All history me side summary, Habits ka title beech me, Compare weeks ke cards me khali jagah.
- **Ab:** Client profile (coach + admin) → Coaching card me Next session / "No session booked" + **Book session**, ⋯ menu
  me **Book a session**; Calendar wala New session drawer client pehle se chuna hua (admin: trainer bhi), toast + Undo.
  Client web: main pages 1080 tak, andar ke pages 760 tak, sab beech me; ek jaisa "‹ Back" + title; All history ek
  column (summary upar); Compare weeks ‹ week › ek line me; Body measurements ke columns web par chaude. Phone same.
- **Kyun:** Probid 2 Dec (dono plan OK).
- **Updated:** app trainer/calendar (cal_drawers bookSessionFor, cal_model loadTrainers), client_profile (cp_screen,
  cp_model, cp_overview), core/widgets/client.dart (caWideW / caNarrowW, CaPinned header left), client progress
  (pages, weeks), train_history histPage, exercise_details, checkins_parts, more (privacy, profile, about); backend
  test test_trainer_calendar.py · Decision D-106

## 2026-12-02 (34) · Units & preferences back; client units everywhere
- **Pehle:** Client More me Units & preferences row hidden thi. Sab jagah kg / cm / L hi dikhta tha, choice ka koi
  asar nahi tha. Sheet me "Week starts on" bhi tha.
- **Ab:** Row wapas (phone + web). Client jo units chune (kg/lb, cm/in, litres/fl oz) wahi uske pure app me: Home,
  Train, workout logger + edit, exercise details charts / records, history, Progress (chart, goal, weeks, compare,
  measurements, log weight), check-ins, Food / Water / habits, setup. Server ke likhe texts (My activity, History,
  account, check-in review, PB push) bhi client ke unit me. Data server par kg / cm / ml hi rehta hai; weight ab 2
  decimal tak save hota hai taaki lb me likha weight wapas same dikhe. Coach / admin hamesha kg / cm / L dekhte hain.
  "Week starts on" hata diya.
- **Kyun:** Probid 2 Dec (plan OK), "Week starts on remove kar do".
- **Updated:** backend common/units.py, accounts/authentication.py, common/middleware.py, activity, training,
  checkins (model + migration 0013), clients (model + migration 0014, history, account, onboarding), tests
  test_units_d105.py; app lib/app/units.dart + client screens (more, train, workout, exercise details, progress,
  checkins, home, food / water, habits, setup) · Decision D-105

## 2026-12-02 (33) · Automation one page; Emails & alerts simple list
- **Pehle:** New automation me starters modal + step list (Wait / Send / Form) thi, time sirf half-hour dropdown me.
  Emails & alerts me list + editor + preview teen column me the, message band karne ka switch nahi tha.
- **Ab:** New automation ek page: When (trigger dropdown groups me, real date picker, real time picker, day chips),
  Who (All / trainer ke clients / pick clients), Title + Message + variables, Push / In-app / Email, optional "send
  again after N days if no reply", side me Preview + "In plain words". Save as draft / Turn on. Purani step
  automations purane builder me chalti rahti hain. Emails & alerts: ek simple list, har row me channel icons,
  On / Off switch (sign-in / team = Always on), Preview modal, Edit drawer (title, message, email subject, channels).
- **Kyun:** Probid 2 Dec (list item 3), plan OK 2 Dec.
- **Updated:** backend automations (model, migration 0002, engine steps_of, views), notifications (MessageTemplate.on,
  migration 0008, send_text, serializer); app automation_simple_screen (new), automations_screen / common, router,
  emails_screen, emails_editor (new); tests test_automation_simple, test_emails_alerts · Decision D-104

## 2026-12-02 (32) · Logger groups + client's own exercise order; Help & support contact from Settings
- **Pehle:** Logger me exercises ek list me the, group (Core / Superset …) nahi dikhta tha, aur client order badal
  nahi sakta tha. Help & support me gym hours sirf seed se aate the, WhatsApp admin badal nahi sakta tha.
- **Ab:** Logger me group header (CORE · 2 exercises …) + Reorder; sheet me group ↑ ↓ aur group ke andar exercise ↑ ↓,
  Save order. Order workout par save hota hai (`WorkoutLog.order`), History aur coach log usi order me. Settings →
  General me WhatsApp + Gym hours; client Help sheet me dikhte hain.
  Reorder sheet flat (card / box nahi). Web par keyboard: Tab / Shift+Tab se har button / row par focus, Enter ya
  Space se tap, Esc se modal band. Web debug ke red console lines (ERR_INSUFFICIENT_RESOURCES) ke liye
  `app/tool/web_debug.bat`.
- **Kyun:** Probid 2 Dec (list item 2 aur 4; phir: console errors, keyboard, flat reorder sheet).
- **Updated:** backend training (model, migration 0017, serializer, save_state), gym serializer, clients/account;
  app workout_model / workout_screen / train_model / cp_logs_detail / settings_screen / more_sheets; tests
  test_logger_order, test_client_about · Decision D-103

## 2026-12-02 (31) · Exercise page video on top; Progress chart chips
- **Pehle:** Exercise page par How to / Form cues / Muscles tabs me the, video right side me chhota. Client profile
  Progress ka chart sirf Weight dikhata tha.
- **Ab:** Exercise page: video upar, uske neeche How to, Form cues, Muscles ek ke neeche ek (tabs nahi); right me
  Default sets, Details, Used in. Progress chart par chips: Weight, Body fat, Waist, Hips, Chest, Arm … (jo naapa
  gaya ho), unit aur dates chip ke hisaab se.
- **Kyun:** Probid 2 Dec (exercise page option b; Progress plan OK).
- **Updated:** app library/exercises/detail_screen.dart, trainer/client_profile/cp_progress.dart · Decision D-102

## 2026-12-02 (30) · Package: Monday start, plans change only in the package builder
- **Pehle:** Package kisi bhi din start ho sakta tha. Running package me plan badalne ke liye Workout / Meal plan tab
  ka "Replace with another plan" assign drawer khulta tha; "Edit details" ek modal tha (sirf naam / price / payment).
  Builder me plans dropdown the (search nahi). Converted package par "Made from the plans … already had" (i) dikhta
  tha. History me package nahi tha.
- **Ab:**
  - Package hamesha Monday se. Naya package default agle Monday se; date picker me sirf Monday.
  - "Edit package" builder kholta hai (modal nahi): details + plans badal sakte hain, length aur start lock. Running
    package me naya plan agle Monday se (Probid); tab tak purana plan chalta hai, card par "FROM MON 7 DEC: A → B".
    Monday ko purana plan Sunday tak khatam, plan history me rehta hai; card par "PLAN CHANGES: was A → now B".
  - Workout / Meal / Supplements tab ⋯ → "Change in package", khali slot ka "Add to package" bhi builder kholta hai.
    Assign drawer ab client profile se nahi khulta. Habits ka "Edit for X" hata, ⋯ → Change in package.
  - Builder me har plan ki list search ke saath (lagbhag 240 px oonchi), har row me naam + line (weeks / days / level,
    kcal / diet, supplements count, habit target). Habits multi-select.
  - "Made from past plans" info hata; migration 0004 us note ko bhi saaf karta hai.
  - History tab: "Plans over time" me sabse upar Package row; Journey me package start / finish / plan change.
  - Fix: plan beech me badle to header "Workouts x/y", adherence, Last 7 days, trainer home % aur check-in review
    purane plan ke din bhi ginte hain (`metrics.planned_days`).
- **Kyun:** Probid 2 Dec (points 2, 3, 4, 5, 6, 8).
- **Updated:** backend packages (services `next_monday`, `_start_slot` / `_stop_slot` / `_change_plans`, model
  `changes` + migration 0004, `pending` + migration 0005, roll applies it on Monday, serializer, options `line`), clients/history.py, clients/metrics.py
  (`planned_days`), activity/trainer_home.py, checkins/review.py, checkins/client_page.py, tests
  (test_packages_n, test_client_history); app cp_package.dart (builder edit mode, `PlanList`, Monday picker, changes
  on the card), cp_plans.dart · Decision D-101

## 2026-12-01 (29) · Circuit (tracker P)
- **Pehle:** Plan me sirf normal exercise aur superset the. Circuit (kuch exercises ek ke baad ek, rounds me) nahi ban sakta tha.
- **Ab:**
  - Program builder aur client profile ke plan editor me "Add circuit" (Add exercise ke saath, day ⋯ me bhi).
  - Add / Edit circuit drawer: naam, rounds, exercises ke beech rest (default Off), rounds ke beech rest, exercises
    order me (reps ya time, optional weight).
  - Plan me circuit hara band hai (⋯ Edit circuit / Move / Ungroup / Delete), andar exercises 1, 2, 3.
  - Client logger: ek card, ROUND 1, 2, 3 … har round me har exercise ki row. Round ka last exercise tick hote hi round
    apne aap done (time ke saath), rest timer apne aap (exercises ke beech agar set ho, rounds ke beech). "+ ADD ROUND".
    Workout clock ke neeche "Round 2 · 0:45".
  - Client history aur coach Logs: circuit round by round (time, har exercise ke reps / weight, rest planned vs rested).
  - Volume: circuit me sirf weight × reps; bodyweight exercise ka body weight nahi gina jata (P4).
- **Kyun:** Probid: "jaise cardio aata hai, waise"; tracker P1–P7.
- **Updated:** backend training (model `circuit`, migration 0016, serializers, services `normalize_circuits` /
  `circuit_rounds`), common/calc.py, tests/test_circuit_p.py; app builder_screen, builder_model, circuit_drawer (new),
  exercise_form, cp_plans*, client/train workout_model / workout_screen / train_model / train_history /
  circuit_log (new), cp_logs_detail, app_icons (`repeat`), colors (`ci*`) · Decision D-100

## 2026-12-01 (28) · Exercise drawer for the coach; no Logs → Exercises tab; new Edit exercise
- **Pehle:**
  - Logs me "Exercises" tab tha. Exercise par tap karne se client wala full page khulta tha.
  - Plan me exercise tap par purana drawer khulta tha (sirf video, numbers aur how-to).
  - "Edit exercise" drawer me purane chhote boxes the (Sets / RPE typed, BPM do alag box, koi check nahi).
- **Ab:**
  - Logs → Exercises tab aur uski API hat gayi.
  - Exercise par tap karne se ek drawer khulta hai: About · History · Charts · Records. Ye wahi widget hai jo client
    app me hai, isliye numbers same hain.
    - Plan me: About ke upar "In this plan" (Sets / Reps / Rest / Load / RPE / Tempo, notes), aur footer Swap / Edit for X.
    - Workout log me exercise ke naam par tap: wahi drawer.
    - Program builder me ⋯ → Exercise details: sirf About, library se.
  - "Edit exercise" builder ke "Edit sets and rest" wala hi form hai (`ExerciseSetsForm`):
    - Sets aur RPE stepper, Reps hint ke saath, rest wheels, warm-up / drop / per-set rest, rest lock;
    - Tempo, Load, cardio ke liye BPM range (checks ke saath), note.
    - Upar exercise card hai: picture, Swap, Alternatives.
    - Phone par Previous / Next ek line me hain.
  - Program builder me "Edit sets and rest" ka modal hata diya (Probid: "ye modal ki need kya hai"). Ab wahan bhi
    yahi Edit exercise drawer hai (Alternatives, Previous / Next, Done); menu ka naam "Edit exercise".
- **Kyun:** Probid 1 Dec ("logs me exercise ka tab ... jaroorat nahi ... drawer me show karna hai", "Edit exercise
  ... ache se new banao ... jo details create me hai vo edit me ho").
- **Updated:**
  - backend: apps/training/{views,services}.py (`exercises` action / `exercise_list` hataye), tests/test_logs_audit_m73.py.
  - app:
    - client/train/exercise_details.dart (`ExerciseDetailsBody`);
    - core/widgets/overlays.dart (`bleed`, phone title follows ‹ ›);
    - trainer/client_profile/{cp_plans_parts,cp_logs,cp_logs_detail,cp_plans_edit,cp_plans_model}.dart;
    - library/programs/{exercise_form (naya),builder_sheets}.dart.
  - docs: api-endpoints, status.md, WORK-TRACKER, CURRENT.md.
  - Decision D-99.

## 2026-12-01 (27) · Meal plan = ek hafta (Mon–Sun), din ke hisaab se meals
- **Pehle:** Library meal builder me sirf "har din" ke meals the; kisi ek din ke alag meals sirf client ki copy me ho sakte the. Copy day / copy meal nahi tha.
- **Ab:**
  - Meal plan ek hafta hai jo repeat hota hai.
  - Builder me Mon–Sun strip hai jisme har din ki kcal dikhti hai, aur alag din par dot.
  - "Apply to every day" on ho to change saato din me jaata hai, off ho to sirf us din.
  - "Copy <day> to…" aur meal ⋯ → "Copy meal to…" bhi hain.
  - Calories card chune hue din ka hai; hafte ka average bhi dikhta hai.
  - Client profile ke "Edit for X" me bhi builder jaisa meal header, Copy day to… aur Copy meal to… hai.
  - Plan ke numbers ab hafte ka average hain.
  - Client ka aaj ka logged meal naam se naye din ke meal par chala jaata hai.
  - Client app me us din ke meals dikhte hain.
- **Kyun:** Probid 1 Dec ("ek week ka plan … days … copy and add edit").
- **Updated:** backend nutrition services (sync_meals week, _carry_week, sync_targets average, duplicate keeps days), serializers (structure days, planned average), views; tests test_meal_week_d98.py; app library nutrition meal_builder_model / screen / sheets (showCopyDaysModal), client_profile cp_plans_meal_edit; docs api-endpoints · Decision D-98

 Package: client profile me builder, plans sirf package se, client ko My package
- **Pehle:** Client ko har plan alag se assign hota tha (header "Assign plan", library "Assign to clients"). Package ka koi system nahi tha (D-55 wala hidden).
- **Ab:**
  - Client profile ka tab "Package" hai; pehla segment Package: chal raha package, Up next (Draft / Scheduled), Past packages, At risk banner.
  - "New package" se builder usi tab me khulta hai (workout editor jaisa). Usme naam, price, service type, 4 / 12 / 26 / Custom weeks, workout / meal / supplements / habits, start date, Notify, amount paid + date, note.
  - Ek time par ek package chalta hai. Agla package Draft rehta hai aur aakhri 15 din me Schedule hota hai.
  - Alerts 15 / 10 / 5 din pe aate hain; 10 din se At risk dikhta hai.
  - Library ke Assign buttons chhupe hain.
  - Client ko Profile / My account me "My package" card, More me row, aur Home par "Your plan starts on …" dikhta hai.
  - Purane plans Active package ban gaye.
  - Follow-up (Probid): phone Profile page ab bina cards ke sections me hai (Personal details, My package, Goal, My activity); label-value rows me value ab right side par (pehle beech me aati thi, More ke sab sheets me bhi theek); Program / Plan dates rows hataye. Coach package panel: "Made from the plans…" line hatai, uski jagah naam ke paas info icon; builder ke notes bhi info icon me.
- **Kyun:** Probid 1 Dec (tracker N; "package page nahi … client profile me hi builder … client panel me details").
- **Updated:** backend apps/packages (models, services, serializers, views, urls, migrations 0001–0003, packages_report), notifications 0007 + defaults + reminders, clients metrics/account, activity dashboard, seed_demo; tests test_packages_n.py, test_emails_alerts.py; app client_profile cp_package (new) / cp_plans / cp_model / cp_screen / cp_plans_parts, library lib_common + programs / nutrition / habits, client more (more_package new) + home; docs api-endpoints, data-model · Decision D-97

## 2026-12-01 (25) · Plan weeks, Swap day, Copy week to…, Import, exercise alternatives
- **Pehle:** Client profile ke plan edit me weeks nahi the (sirf ek week). Copy week sirf agle week me. Purane plan se exercises laane ka tareeka nahi. Din swap nahi hote the. Exercise ka koi alternative nahi.
- **Ab:** (1) Client plan edit me W1…W8 pills ("Now" wala week), "Carry to later weeks" toggle. (2) Builder week ⋯ → "Copy week to…" (koi bhi weeks, All later weeks, new week; overwrite se pehle confirm, Undo). (3) "Import from a plan": client ke plans ya library program → week → day → exercises tick. (4) Swap day: client Train → ⋯ → Swap day (aaj ko is hafte ke baad wale din se); admin / coach profile → Plans → Workout ⋯ → Swap days this week (koi bhi do din aaj se). Sirf is hafte; plan same; Undo; activity log; Train par "Swapped with Wed", profile par "Swapped this week only". Coach ka swap client undo nahi kar sakta. (5) Exercise alternatives (max 4): builder exercise ⋯ → Alternatives, client plan edit row button; naam ke neeche "Or: …"; logger me Skip → reason → "Do X instead".
- **Kyun:** Probid 1 Dec (tracker Q1–Q4 + alternatives "food swap jesa, 3-4 max").
- **Updated:** backend training models (DaySwap, alternatives; migrations training 0014, 0015), swaps.py, views.py, urls.py, serializers.py, services.py, clients/metrics.py; tests test_day_swaps_q3.py, test_exercise_alternatives_q5.py; app library/programs builder_model/screen/sheets, client_profile cp_plans/cp_plans_edit/cp_plans_model, client/train swap_sheet/train_screen/train_model/exercise_picker/workout_screen; docs api-endpoints, data-model · Decision D-96

## 2026-12-01 (24) · Send notification to a client, picked clients or all
- **Pehle:** Client ko apna likha notification bhejne ka koi tareeka nahi tha (sirf template wale aur "Send check-in reminder").
- **Ab:** Client profile par bell button (phone par ⋯ → Send notification) aur Clients list par "Send notification" button. Modal: Title (50), Message (500), Push / In-app; Clients list me All clients ya Pick clients (search, Everyone). Neeche "Sent before" list (date, kisko, channel, kisne; ek client par "no phone app" / "read"). Trainer sirf apne clients ko. Client profile header 600–760 width par buttons naam ke neeche (naam ko jagah).
- **Kyun:** Probid 1 Dec (tracker O: tab nahi, modal + button, clients list par send to all).
- **Updated:** backend clients/custom_notify.py, clients/views.py, tests test_custom_notification_o.py; app trainer/clients/send_notification_modal.dart, clients_screen.dart, client_profile/cp_screen.dart; docs api-endpoints · Decision D-95

## 2026-12-01 (23) · Vimal deletes any invite link; automation save never "Not found"; Emails & alerts tab error fixed
- **Pehle:** (1) Main invite link delete nahi hota tha, aur Invite links kholte hi missing main link phir ban jaata tha. (2) Automation builder me khuli automation server par na mile (doosre tab me delete, ya local database reset) to Save as draft / Turn on "Could not save · Not found" dikhate the. (3) Emails & alerts me Push / Email → WhatsApp (ya ulta) tab badalne par debug me laal error "Cannot interpolate between finite constraints and unbounded constraints" (box.dart:510): WhatsApp me Subject / Title field nahi hota, isliye Message box (kai line) pichhle ek-line field ki jagah aakar animate hota tha.
- **Ab:** (1) Vimal koi bhi link delete kar sakta hai, main bhi (Undo ke saath); trainer apna main link delete nahi kar sakta, sirf off. Main link sirf trainer add hone par banta hai (aur migration `clients 0013` ek baar sabko jinke paas nahi hai); list / `mine` padhne par kabhi nahi banta, delete kiya hua wapas nahi aata. `mine` ab link na ho to 204. (2) Save par automation server par na mile to builder screen par jo hai use nayi automation ke roop me save karta hai aur uske naye address par chala jaata hai. (3) `AppTextField` ka box ab one-line aur multi-line ke liye alag (key), aur Emails & alerts ke Subject / Message fields ko apni key; tab badalna saaf.
- **Kyun:** Probid 1 Dec.
- **Updated:** backend clients/views.py, services.py, migration clients 0013, seed_demo, tests test_invite_main_links_78.py; app core/widgets/input.dart, admin/emails/emails_screen.dart, admin/automations/automation_builder_screen.dart, admin/clients/invite_links_modal.dart · Decision D-94

## 2026-12-01 (22) · Every trainer and Vimal has a main invite link; links follow when a trainer leaves
- **Pehle:** Invite links sirf haath se bante the; demo me sirf Aman ka ek link tha, isliye baaki trainers ka koi link nahi dikhta tha. Trainer hatane par uske links uske naam par reh jaate the.
- **Ab:** Har trainer ka aur Vimal ka (app ka link) ek **main link** apne aap banta hai (naya trainer banate hi, aur Invite links kholte hi jo missing ho). Main link: koi end date / limit nahi, sign-ups Approvals me, delete nahi hota (sirf off). Vimal ke link se aane wala bina coach ke Approvals me aata hai, Vimal trainer chunta hai. Invite links modal me apna main link pehle khulta hai, list me "Main link" badge, main par Delete nahi. Trainer profile ⋯ → Invite link us trainer ka link kholta hai. Trainer deactivate karne par uske saare links usko jaate hain jise saare clients mile (Share / koi nahi = Vimal), "From <naam>" label ke saath; purana share kiya link chalta rehta hai. Deactivated trainer ka bacha hua link off.
- **Kyun:** Probid 1 Dec (tracker 78; Vimal ka link bhi ho, sign-ups Approvals me).
- **Updated:** backend clients/{models,services,views,serializers}.py, migration clients 0012, trainers/views.py, seed_demo, tests test_invite_main_links_78.py; app admin/clients/invite_links_modal.dart, admin/trainers/trainer_profile_screen.dart · Decision D-94

## 2026-12-01 (21) · Meal plan numbers from the foods, water target, mouse wheel on chip rows, scrollbar gutter, option rename
- **Pehle:** New meal plan modal me "Calories per day" daalna padta tha; Edit targets me calories / protein / carbs / fat haath se, jo foods se alag ho sakte the. Plan cards alag height ke, meal-time tags kai lines me. "Clients on this plan" card me koi number nahi. Water target sirf Habits → Water habit edit se. Chips / tabs ki row mouse wheel se nahi chalti thi (sirf trackpad). Scrollbar list ke rows ke upar aata tha (form builder). Onboarding profile sawal ke option ka naam badal nahi sakte the. Body fat % Progress tag me tha jabki app khud nikalta hai.
- **Ab:**
  - Tracker 79: plan ki calories, protein, carbs, fat = foods ka jod (`nutrition.services.sync_targets`, har Save par, library aur client copy dono). New plan modal me sirf naam + diet. Builder me "Edit targets" aur Fibre nahi (Probid: sirf water rakho); Water cell plan ka default dikhata hai, "Set per client on their profile". Add / Edit meal me sirf naam + time. Builder targets card: foods ka total, har macro ka "% of calories". Plan cards ek row me barabar height, meal tags ek line + "+N" (tooltip me baaki). "Clients on this plan" me har client ka din ka total (custom copy ka apna). Client profile → What X sees → Water → **Target** (500–8000 ml, 250 ke steps) = client ke water habit ka apna target; water card, reminder, Habits sab wahi dikhate hain. Migration `nutrition 0012` purane plans ke numbers foods se bharta hai.
  - Mouse wheel: chhoti sideways row (chips, tabs, week strip; 140 px tak oonchi) par cursor ho to wheel use left-right chalata hai, row ke end par page scroll hota hai. Badi tables page ke saath hi scroll. Poori app me (`core/widgets/app_scroll_behavior.dart`).
  - Scrollbar: computer par har upar-neeche scroll hone wali list ko scroll hote waqt right me 10 px ki apni jagah milti hai, scrollbar rows ke bagal me chalta hai, kabhi row ya uske buttons ke upar nahi.
  - Onboarding profile sawal ke options ab rename ho sakte hain: value (jo profile bharti hai) wahi rehti hai, naya naam `settings.opts[i].label` me, setup step aur check-in form wahi naam dikhate hain.
  - Body fat % Progress tag list se hata (app khud nikalta hai; purane sawal "Body fat (%)" dikhate hain). Pick at least / Pick up to ke neeche samjhane wali line (Quick pick step ki line Probid ne hatwayi).
- **Kyun:** Probid 1 Dec (tracker 79 baaki points, screenshots: chips wheel, scrollbar, option rename, body fat tag, quick pick, pick limits).
- **Updated:** backend nutrition/{services,serializers,views,models}.py, migration 0012, clients/{serializers,toggles}.py, checkins/serializers.py, clients/onboarding.py, seed_demo, tests test_meal_plan_targets_79.py + test_question_types_m76.py; app core/widgets/app_scroll_behavior.dart, app/app.dart, library/nutrition/*, client_profile/cp_toggles.dart, admin/forms/*, checkins model/parts, setup_screen · Decision D-93

## 2026-12-01 (20) · Rest-day exercises count like a normal workout
- **Pehle (19):** Rest day ki exercises optional thi: adherence me planned nahi, reminder nahi, skip = miss nahi.
- **Ab:** Probid ne card par "Normal workout jaisa" chuna. Rest day jisme exercises hain wo planned workout hai: adherence (`planned_workout_days`), workout reminder, coach "didn't train" notice, Progress missed row, check-in review "Not done", account training days, Home "X of Y workouts". Khali rest day pehle jaisa. Home card "Rest day workout", Train note "Rest day workout from Aman. Keep it light." Builder / client plan editor ke texts se "optional" hataya.
- **Kyun:** Probid 1 Dec card answer.
- **Updated:** backend training/models.py (`ProgramDay.has_workout`), clients/{metrics,account}.py, notifications/reminders.py, checkins/{progress,review}.py, activity/dashboard.py (`rest_work`), tests/test_rest_day_work.py; app home, train, library builder, client plan editor texts; docs D-92, WORK-TRACKER 75b

## 2026-12-01 (19) · Rest day can carry optional exercises (cardio, mobility)
- **Pehle:** Rest day par exercise nahi aa sakti thi. Library builder me "Make rest day" exercises chhupa deta tha, client plan editor me Rest chunne par exercises hat jaati thi, aur client ko rest day par kuch nahi dikhta tha.
- **Ab:** Library plan aur client profile plan edit, dono me rest day par "Add exercise" ("Add optional exercise"). Khali rest day bhi chalta hai. Rest day ke exercises "optional" hain: client ke Train page par "Rest day · Cardio", note "Optional light work from Aman. Skipping it is fine…", Start workout, logger normal. Home card "Rest day · optional" + Optional tag, hero line "Rest day today. Optional: Cardio.", "X of Y workouts done" me nahi gina jata. Adherence me planned nahi (na kare to miss nahi), reminder nahi jata. Rest bana dene par exercises optional ban kar rehti hain (hatani ho to Remove). Chhote fixes: "1 exercise", "1 set".
- **Kyun:** Probid 1 Dec: "rest day pe coach hame exercise de sakte hai… khali rahe to bhi ok". Adherence ka sawal card par hai; recommended "Optional" banaya.
- **Updated:** backend training/{models,views}.py (rest day title, train data), activity/dashboard.py (`optional` on Home strip), tests/test_rest_day_work.py; app library/programs/{builder_screen,builder_model}.dart, trainer/client_profile/{cp_plans_edit,cp_plans}.dart, client/train/train_screen.dart, client/home/{home_model,home_screen}.dart; docs WORK-TRACKER, CURRENT, status · Decision D-92

## 2026-12-01 (18) · Plan: every set's own rest and an extra timer after it (M75)
- **Pehle:** Plan me exercise ka ek rest tha (aur warm-up / drop ke baad ka rest + lock), cardio ka BPM range. Kisi ek set ka alag rest ya rest ke baad doosra timer nahi de sakte the.
- **Ab:** Edit sets and rest (library plan) aur client profile → plan → Edit exercise drawer me "Rest for each set": Set 1…N, har set "Same as Rest" ya apna time (minute / second wheels), "+ Extra timer" (jaise 1 min "Walk"), × se hatao, "Reset all". Plan table / card me Rest "Per set" dikhata hai, client plan me "Set 2: 2 min + 1 min Walk". Client logger: us set ke baad plan ka rest, rest khatam hote hi extra timer apne aap (sheet aur line par uska naam), Skip dono band karta hai. Set ke neeche line "2:00 + 1:00 Walk". Coach Logs me planned = rest + extra. Client ka apna "this set" rest plan se upar; lock wala rule same.
- **Kyun:** WORK-TRACKER M75 (Probid 1 Dec "75 karo"). Circuit (P) Probid ne baad ke liye rakha.
- **Updated:** backend training/models.py (`ProgramExercise.set_rests`, migration training 0013), serializers.py (validation, `rest_coach` per set), services.py (copy / save); tests/test_plan_set_rests_m75.py; app library/programs/{set_rests,builder_sheets,builder_screen,builder_model}.dart, trainer/client_profile/{cp_plans_edit,cp_plans_model}.dart, client/train/{train_model,workout_model,workout_screen}.dart, test/set_rests_test.dart; docs WORK-TRACKER, data-model, CURRENT, status · Decision D-91

## 2026-12-01 (18) · Phone question: each country's own number length
- **Pehle:** Sirf India (+91) par 10 digit check; baaki har country par 6–13 digit, hint "Phone number".
- **Ab:** Badi countries ki apni length (UAE 9, Singapore 8, UK 10, US/Canada 10, China 11, Germany 10–11 …), hint "9-digit mobile number" jaisa, zyada digits type nahi hote; server bhi wahi check karta hai. Baaki countries 6–13. Onboarding setup bhi same.
- **Kyun:** Probid 1 Dec ("sare jo country hai unke jesa field").
- **Updated:** app core/data/country_codes.dart (`phoneDigits`, `phoneHint`), client/checkins/checkins_parts.dart (CkPhone), auth/setup/{setup_state,setup_screen}.dart, admin/forms/forms_common.dart; backend apps/checkins/services.py (`PHONE_DIGITS`), tests/test_question_editor_nov30.py

## 2026-12-01 (17) · Client profile → Logs → Exercises: every exercise with its History and Records (M74)
- **Pehle:** Coach kisi exercise ki History / Records sirf workout kholkar exercise ke naam par tap karke dekh sakta tha. Client ne kaunse exercises kiye aur unke records kya hain, ek jagah nahi tha.
- **Ab:** Client profile → Logs me naya "Exercises" tab: range me kiya har exercise, kitni baar (range + all time), last kab, heaviest set, best 1RM, best volume, PRs. Records all time aur `calc.records` se, wahi code jo client app ka Records tab use karta hai, isliye dono me same numbers. Row tap = client app wala exercise page (About · History · Charts · Records), seedha Records par khulta hai.
- **Kyun:** WORK-TRACKER M74 (Probid 1 Dec "Ok").
- **Updated:** backend apps/training/{services,views}.py (`exercise_list`, `clients/<id>/workouts/exercises/`), tests/test_logs_audit_m73.py; app trainer/client_profile/cp_logs.dart, client/train/exercise_details.dart (`tab`); docs/architecture/api-endpoints.md, docs/WORK-TRACKER.md

## 2026-12-01 (16) · Client profile workouts and meals: Edited badge, every change old → new (M73)
- **Pehle:** Workout edit history me sirf "Bench Press: sets changed" ya "Start and end time", kya tha kya hua nahi. Logs → Workouts table me workout badla gaya ho to pata nahi chalta tha. Client ke meal edits (portion badalna, food hatana, Undo, option badalna) ka koi record nahi tha (sirf swap ki activity row).
- **Ab:** Workout edit: har set purani → nayi ("Bench Press set 2: 60 kg × 8 → 62.5 kg × 8"), time "7:00 am – 7:45 am → 7:10 am – 7:50 am", sets badhe / ghate to kaunse, exercise hata / joda to uske sets; kisne aur kab. Detail drawer me purani value kati hui, nayi bold. Activity drawer me "What changed" section. Meals: portion change (har food grams old → new), off-plan amount, food hatana (amount + kcal → Removed), Undo (Logged → Not logged), swap, option switch: har ek ki audit row (kisne, kya, purani, nayi, kab), Activity feed me bhi. Logs → Meals day drawer me "Changes after logging". Workouts aur Meals table me "Edited" badge. Cardio target vs mila BPM set par pehle se dikhta hai.
- **Kyun:** WORK-TRACKER M73 (Probid 30 Nov plan, 1 Dec "Ok kro").
- **Updated:** backend apps/training/{services,views}.py, apps/nutrition/{services,views}.py, apps/activity/detail.py, tests/test_workout_edit_h.py, tests/test_logs_audit_m73.py (naya); app trainer/client_profile/{cp_logs,cp_logs_detail}.dart; docs/architecture/api-endpoints.md, docs/WORK-TRACKER.md

## 2026-12-01 (15) · Scale "Other" answer, every country's phone code, preview and client forms drawn by the same widgets
- **Pehle:** Scale sawal par sirf numbers, apna jawab likhne ka option nahi. Phone sawal me kuch hi country codes, client code badal nahi sakta tha. Preview aur client survey form me number hamesha saada box (coach ne Stepper chuna ho tab bhi), short / long par suggestion chips nahi, body measurements saada text box (survey) / sirf naam aur "—" (preview), photo preview ek chhota box. Preview ke sawal client card jaise nahi dikhte the.
- **Ab:** Scale editor me 'Add an "Other" option' switch: client "Other" chun kar apna jawab likhta hai (box khud focus leta hai), server "Other: …" save karta hai, progress tag me nahi jata. Phone: ~195 countries ki searchable list (naam, code, flag; India upar), coach starting code chunta hai, client koi bhi chun sakta hai; onboarding setup me bhi wahi picker. Naye shared widgets `checkins_answers.dart`: CkNumberAnswer (Stepper ya Field, min/max, unit, quick pick, compare line), CkTextAnswer (suggestion chips), CkMeasuresAnswer (cm / inch + tiles). Preview, survey form aur weekly check-in teeno yahi use karte hain, isliye admin aur client me koi farak nahi. Preview me har sawal client jaisa card (number + Optional tag), photo ke client jaise khaali slots.
- **Kyun:** Probid 1 Dec (scale me Other, sab countries ka code, preview aur client forms ache se arrange).
- **Updated:** app client/checkins/{checkins_answers (naya),checkins_parts,checkins_form,checkins_daily,checkins_weekly}.dart, core/data/country_codes.dart (naya), core/widgets/{country_picker (naya),input}.dart, admin/forms/forms_common.dart, auth/setup/{setup_screen,setup_state}.dart; backend apps/checkins/{serializers,services}.py, tests/test_question_editor_nov30.py

## 2026-11-30 (14) · Question editor redesign, own scales, date ranges, measurements in cm / inch, buttons with tooltips work again
- **Pehle:** Form builder ka Preview (aur tooltip wala har AppButton, jaise Publish) tap par kuch nahi karta tha: button ke andar ka tooltip tap le leta tha (phone tooltip change se). Question editor me buttons poori width ke, options ke cards lambe, "Show this question" har sawal par. Scale sirf 1–5. Date sirf ek date / age. Photo names textarea me. Measurements me body fat, sab pehle se selected, unit coach chunta. Phone code type karna padta.
- **Ab:** Tooltip ab button ke andar tap nahi leta (long press par dikhta), poori app me. Editor: har type ki settings ek grey panel me, chhote segment buttons. Options ek line ke (↑↓, icon, title, pencil = subtitle / hint / None, delete). Scale: 1–5 (har number ka word) / 1–10 / 0–10 (dono end ke words); progress tag sirf 1–5 par. Yes / No: follow-ups usi sawal ke andar "If Yes, ask" / "If No, ask"; builder me parent ke neeche indent, parent delete = follow-ups bhi (Undo). "Show this question" hata. Photo: kitni photo (1–6) + har photo ka naam. Measurements: body fat / muscle mass nahi, sirf chuni hui jayengi, "Must fill" chips; client card par cm / inch khud chunta (`_unit` ke saath bhejta, Progress cm me). Date: One date / From – to, Past / Today on / Any, "This is a date of birth" switch par hi age limits. Phone: country code dropdown. Activity detail drawer: cards ke upar spacing + "What" row. Onboarding setup bhi same scale / date range widgets use karta hai.
- **Kyun:** Probid 30 Nov (question types ache karo, Preview kaam nahi kar raha, activity cards upar chipke).
- **Updated:** app core/widgets/{hover,tooltip}.dart, admin/forms/{forms_common,options_editor,form_builder_screen}.dart, admin/activity/activity_detail.dart, client/checkins/{checkins_model,checkins_parts,checkins_weekly}.dart, auth/setup/setup_screen.dart, test/button_tooltip_test.dart; backend apps/checkins/{serializers,services,review}.py, apps/activity/detail.py, tests/test_question_editor_nov30.py

## 2026-11-30 (13) · Activity feed: tap a row for details, meal logs in the feed, coach edits old → new
- **Pehle:** Activity log aur client profile Activity ki rows tap nahi hoti thi. Meal log feed me aata hi nahi tha. Coach client edit kare to sirf "edited client details", kya badla pata nahi.
- **Ab:** Row tap = drawer: workout (exercises, har set kg × reps / time / BPM, cardio target vs mila BPM, volume, effort), meal (foods, quantity, time, kcal + P/C/F), check-in (answers), change (purani → nayi, kisne, kahan se). "View client" client profile ke sahi tab / log par kholta hai (profile ke andar wahi tab badal deta hai). Meal log ab feed me ek row per meal per din ("logged Breakfast"). Coach ka client edit har badli field ki alag row, purani → nayi value aur editor ke naam ke saath (goal / goal weight / date / health pehle ki tarah History rows).
- **Kyun:** WORK-TRACKER M77 (Probid 30 Nov plan).
- **Updated:** backend/apps/activity/{detail,views,services}.py, apps/nutrition/services.py, apps/clients/views.py, tests/test_activity_detail_m77.py, app admin/activity/{activity_detail,activity_screen}.dart, trainer/client_profile/{cp_activity,cp_screen}.dart, app/router.dart, test/activity_detail_test.dart, docs/architecture/api-endpoints.md, docs/WORK-TRACKER.md

## 2026-11-30 (12) · Client toggles: Daily check-in, Weekly check-in, Water (M72, K68); Edit plan from the header
- **Pehle:** Har client ko daily aur weekly check-in card dikhte, plan ho ya na ho (naya client bina plan bhi). Coach kisi client ke liye check-in band nahi kar sakta tha (sirf weekly form "Stop", jo Home nahi maanta tha). Water card sirf water habit se, par profile se on / off nahi. Header ke Assign plan drawer se "Duplicate current" ya "Edit copy after assign" dabane par kuch nahi hota agar Plans tab khula nahi tha.
- **Ab:** Client profile Overview par "What X sees" card: Daily check-in, Weekly check-in, Water switches. Check-ins apne aap plan ke saath (active workout ya meal plan = on, nahi to off); coach on / off kare to wahi chale, "Follow plan" se wapas auto. Off = Home, Check-ins page aur weekly reminder me nahi, daily adherence me nahi gina jata. Water on = gym ki water habit (purani ho to wahi wapas), off = khatam. Edit plan: event Plans tab ke khulne tak rukta hai aur drawer Plans tab khol deta hai.
- **Kyun:** WORK-TRACKER M72 + K68 (Probid 30 Nov plan).
- **Updated:** backend/apps/clients/{models,toggles,serializers,views,overview,metrics}.py + migration clients 0011, apps/checkins/client_page.py, apps/activity/dashboard.py, apps/notifications/reminders.py, tests/test_client_toggles_m72.py, app trainer/client_profile/{cp_toggles,cp_overview,cp_plans,cp_plans_parts,cp_plans_assign}.dart, docs/architecture/api-endpoints.md, docs/WORK-TRACKER.md

## 2026-11-30 (11) · Onboarding on the same question types; builders keep the header and side fixed
- **Pehle:** Onboarding ke profile sawalon ke options code ke order / words me aate the, admin unka look nahi badal sakta tha. Admin ke extra sawal chips me (profile sawalon se alag design), sirf basic check. Form builder aur meal builder me poora page scroll hota tha.
- **Ab:** Builder me onboarding ke profile sawal ke options ka order, subtitle, icon aur hint badal sakte (option set wahi, profile values hain). Setup steps wahi order / look dikhate (goal cards bhi). Extra sawal same option cards me (None, Other, pick limit, Yes / No, 1–5, date, phone, number) aur server unhe form sawal jaisa check karta (`_clean_value`, compare, follow-up No par bhi). Badi screen par form builder: upar aur dono side fixed, sirf sawal scroll; meal builder: meals scroll, right cards fixed.
- **Kyun:** M76 plan (Probid 30 Nov): onboarding questions bhi same types par, aur builder layout.
- **Updated:** backend/apps/clients/onboarding.py, apps/checkins/library.py, tests/test_question_types_m76.py, app auth/setup/{setup_state,setup_screen}.dart, admin/forms/form_builder_screen.dart, library/nutrition/meal_builder_screen.dart, docs/WORK-TRACKER 76

## 2026-11-30 (10) · Question types done well (M76): option cards, Yes + No follow-ups, compare, date, phone, type lock
- **Pehle:** Options ek textarea me ("Option | subtitle"). Follow-up sirf Yes par. Number me decimals / digits nahi, goal weight ka weight se koi rishta nahi. Date / phone sirf onboarding code me. Jawab aane ke baad bhi type badal sakte the. Preview apna alag design.
- **Ab:** Har option ek card: title, subtitle, icon (app ke icon set se), hint (pick karne par dikhe), multiple me "None" (akela) + pick at least / up to. `settings.opts` option order me (`subs` purane apps ke liye). Follow-up Yes ya No par (`show_if.is`). Number: Decimals on/off, Field me max digits, "Compare with" doosra number (client ko "5 kg to lose"; rule less / more server check karta). Naye types Date (past / future / any, age limits) aur Phone (country code; +91 = 10 digit). Jawab aaya to type lock; jawab wale option ko hatane / naam badalne par warning (`forms/<id>/` → `answered`). Builder preview me client ke hi widgets. Client: CkOpt me icon / hint / tick box; form page multiple bhi CkChoice se.
- **Kyun:** Probid 30 Nov: "questions ache se banane padenge... question type ache karne padenge" (M76 plan OK).
- **Updated:** backend/apps/checkins/{models,serializers,services,library,views}.py + migration 0012, tests/test_question_types_m76.py, app admin/forms/{forms_common,options_editor,form_builder_screen}.dart, core/icons/option_icons.dart, client/checkins/{checkins_model,checkins_parts,checkins_form,checkins_weekly,checkins_daily}.dart, test/question_types_test.dart, docs api-endpoints, WORK-TRACKER 76

## 2026-11-30 (9) · Onboarding: numbered questions, scroll to top / to the missed answer, Finish after I agree
- **Pehle:** Next par naya step wahi scroll position par khulta. Sawal bina number. Required chhuta to sirf toast. Finish "I agree" ke bina bhi dab sakta (phir error).
- **Ab:** Naya step (Next / Back / tab) top se. Har step me sawal 1, 2, 3… (title ke aage blue number). Required chhuta = toast + pehle chhute sawal tak scroll, text box ho to cursor usme. Finish / Save tab tak disabled jab tak I agree tick nahi; tick karte hi on.
- **Kyun:** WORK-TRACKER K63–K66 (Probid 30 Nov: "aage K, P karo").
- **Updated:** app/lib/features/auth/setup/setup_screen.dart, docs/WORK-TRACKER.md K, 70f

## 2026-11-30 (8) · Measurements page, meal macros, notification taps, water push once, email design, lighter press
- **Pehle:** YouTube player page khichne par upar atka rehta (neeche kala patta). Body measurements card / sheet boxes wale, subtitles bold-ish. Meal foods par sirf kcal. Food "This week" niche sirf ek line. Images bina loader. Notification tap = sheet. My activity tap = logger / Train / Food page. Water push kabhi 2 baar. Emails sirf plain text, push bina rang / icon. Har card / row / button press par .97 tak dabta.
- **Ab:** YouTube player sirf tap par banta (pehle thumbnail). `AppText.desc` / `descSm` (w400, line height 1.45) saare subtitles me. Measurements card: har row value + rangeen change + "Next measurement" line; sheet plain rows; page me table (Now / Change / Since start). Meal / food rows par P / C / F. This week card: kcal target + chuna din Calories / Protein / Carbs / Fat bars + meals logged. `imgLoading` spinner har network image par. Notification tap = read + seedha page (sheet sirf jab link nahi). Activity tap = sheet me details (workout: volume + har exercise sets / best; meal: har food + macros). Water: 8 pm habit reminder water habit chhodta (water ka apna reminder), aur ek login ka naya FCM token purana token hata deta (ek phone par 2 token = 2 push). Email: HTML design (logo, heading, paragraphs, blue button jo sahi page khole, footer) + plain text fallback; data export email bhi. Push: Android blue colour + same reminder tag (naya purane ko replace kare), web icon / badge, iOS thread. Reminder texts saaf. Press depth size se: button .98, stat .993, row .996, card koi nahi.
- **Kyun:** Probid 30 Nov 17:51 (10 points).
- **Updated:** app core/widgets/{media,hover}.dart, core/theme/text.dart, progress pages + sheets, food_parts / food_screen, more_screen / more_sheets / more_parts, backend apps/notifications/{views,reminders,providers,tasks,email_html}.py, apps/clients/account.py, tests test_push_d80 / test_water_reminder / motion_test, docs/WORK-TRACKER.md 70f

## 2026-11-30 (7) · Phone test round 4: forms follow-ups + units, weekly check-in any time, Privacy & security
- **Pehle:** Form ka har sawal hamesha dikhta tha, Required hamesha. Number sawal sirf kg / cm. Weekly check-in sirf due din se 2 din tak. Privacy & data ek sheet thi, Help & about me common questions + About me coach / contact / terms. Info tooltips sirf mouse hover par.
- **Ab:** `Question.settings.uid` (Yes / No) + `settings.show_if {uid}`: follow-up sirf Yes par dikhta / required, No par uska jawab nahi rakhte (`services.visible_questions`, onboarding extras bhi). Number sawal `settings.unit` lb / in: jawab jaisa likha, Progress metric kg / cm me. Weekly check-in hamesha open (`schedule.current` open = True, `started` = due din aaya, reminders tabhi). Onboarding aaj complete = aaj edit (`status().editable`). Client `/more/privacy` page; About sirf app info. AppTooltip tap / long press par bhi.
- **Kyun:** Probid phone test round 4 (30 Nov 17:31).
- **Updated:** backend/apps/checkins/{services,serializers,schedule,views,client_page}.py, apps/clients/onboarding.py, apps/activity/dashboard.py, apps/notifications/reminders.py, app forms builder, check-in pages, setup, more/privacy_screen.dart, about, tooltip, docs/WORK-TRACKER.md 70e

## 2026-11-30 (6) · Phone test round 3
- **Pehle:** app-wide bouncing scroll; strip ka highlight data aane ke baad; ADD EXERCISES soft blue box; trainer sheet me check-in times aur hamesha Add to calendar; Body card first → now, expand rows; Log measurements me lambi list.
- **Ab:** default scroll wapas; strip turant select; ADD EXERCISES plain text button, last exercise ke neeche line; trainer sheet me session card; check-in schedule Check-ins page par; Body measurements page; sheets naye; Compare chip timeline compare kholta hai (`from=progress`).
- **Kyun:** Probid 30 Nov 16:54 phone test.
- **Updated:** app.dart, exercise_picker, workout_screen, workout_edit, food_screen, habits_screen, checkins_screen, more_sheets, progress_screen / pages / sheets, router, page_title

## 2026-11-30 (5) · Phone test round 2
- **Pehle:** Train strip 2 rows; video khud chalta tha; Reset / Delete top bar me; tabs sirf current content hilata tha; onboarding me har sawal alag design, "Continue · X", sirf +91; Pick an alternative me search nahi.
- **Ab:** Train strip Food jaisi swipe row; bouncing scroll; Reset / Delete / Workout time ⋯ me; finish page simple; CaSwipe pager jaisa (`page:` builder se agla tab saath aata hai); Compare weeks dropdown + ‹ ›; weekly measurements tiles + live body comp (`body_comp` input measures question par); onboarding `_Options` cards, step tabs, Next, country code (backend koi bhi `+<code>` number leta hai); video normal controls; swap-options `q` search.
- **Kyun:** Probid 30 Nov 15:13 phone test.
- **Updated:** app.dart, client.dart (CaSwipe), body_comp.dart, train_screen, workout_edit, workout_screen, logger_menus, exercise_details, progress_screen / pages / weeks / parts, food_screen, checkins_weekly, setup_screen / state, cp_plans_meal_edit; clients/onboarding.py (_phone), checkins/client_page.py (body_comp_input), nutrition/views.py (q); tests

## 2026-11-30 (4) · Phone test round + body fat calculated
- **Pehle:** About / guide me media ki jagah muscle figure aata tha, video par play button; logger me added aur coach wale exercise ek jaise, replacement list ke end me; Train strip ek week; body fat haath se log hota tha.
- **Ab:** About / guide upar media (warna icon), muscles neeche; video autoplay. Logger: Added chip, lines, added = Remove, coach wale = Skip / Replace, replacement skipped ke neeche, Undo par rakhein / hatayein. Picker me added ticked. Strip 2 weeks. Rest edit ke baad sheet wapas. Title 31. Body fat ab measurements (waist, neck, women hips) + profile height / sex se US Navy formula (inches) se banta hai, `Measurement.values.body_fat` me save; weekly check-in detail par `body_comp` (Est. body fat / fat mass / lean mass + change). Formula `GymSettings.body_fat_formula` se badalta hai.
- **Kyun:** Probid 30 Nov phone test + client ka body fat spec.
- **Updated:** exercise_details, exercise_picker, workout_model / screen / edit, train_screen, client.dart, core/widgets/body_comp.dart, checkins_screen, tc_parts, cp_logs_detail; checkins/bodycomp.py, services.save_measures, serializers (body_comp), models DEFAULT_MEASURES, client_page; gym GymSettings.body_fat_formula (migration 0005); training today_plan (14 day strip); tests/test_bodycomp.py, test_client_train.py

## 2026-11-30 (3) · Exercise library from the open exercises dataset
- **Pehle:** exercise library me sirf hamare apne / seed wale exercises the, bahut me steps aur muscles khaali.
- **Ab:** `python manage.py import_exercise_dataset` github.com/hasaneyldrm/exercises-dataset (setup.html guide ke hisaab se `data/exercises.json`) se 1,324 exercises laata hai: naam, body part → muscle group, equipment, target → primary muscle, secondary → also works, English steps, log type (cardio = distance, body weight = bodyweight). Naye built-in bante hain, same naam wale me sirf khaali cheezein bharti hain; `dataset_id` se pehchaan (revert ho sakta hai). GIF / picture © Gym visual: sirf `--media-base <licensed URL>` se `gif_url` lagta hai, tab app me "© Gym visual — https://gymvisual.com/" credit dikhta hai. About me source line "open exercises dataset (MIT)". LICENSE + NOTICE `docs/third-party/` me.
- **Kyun:** Probid 30 Nov: "is repo se lo, likhenge ki is repo se liya hai"; GIF permission Probid Gym visual se lega.
- **Updated:** training models (dataset_id, gif_url, credit; migration 0012), serializers (media fallback, credit), common/management/commands/import_exercise_dataset.py, tests/test_import_exercise_dataset.py; exercise_details.dart; docs/third-party/

## 2026-11-30 (2) · Compare weeks (client), tracker J checked
- **Pehle:** client ke paas do weeks compare karne ka page nahi tha (sirf coach ke paas Compare).
- **Ab:** Progress → Compare weeks: week A vs week B (default last week vs this week, ‹ › se badlo). Workouts, har exercise ka best set (A vs B, tap = details), meals, check-ins, habits, body. Coach ke Compare wale hi numbers (`logs.compare`). J60–J62 check kiye: pehle se bane hue the.
- **Kyun:** Probid 30 Nov: "pehle ye, phir J, phir L".
- **Updated:** clients/views.py (MyCompareView), clients/urls.py, tests/test_my_compare_l69.py; progress_weeks.dart (naya), progress_screen.dart, router.dart; WORK-TRACKER J60–J62, L69–L70

## 2026-11-30 · Exercise details round 2, guide page, Add / Skip exercise
- **Pehle:** About me play guide kholta tha (clip wahin nahi chalta); Records / Charts har exercise ke liye weight wale; "?" purana "Exercise guide" kholta tha; client workout me exercise add / skip nahi kar sakta tha (28 Oct rule).
- **Ab:** About: play = clip wahin muted loop, duration badge; Category (Duration for cardio), Rest timer. "?" = guide page (bina tabs, title = naam). Records / Charts weight / bodyweight / duration ke hisaab se, Lifetime stats ke saath. Logger + edit pages: "Add exercises" (picker) aur Skip (reason, replace ya skip), `WorkoutLog.skipped` me save; added exercises = sets bina program_exercise (`extra_exercises`). Coach ke workout detail aur client history me dikhta hai. Admin form me "Bodyweight" log type.
- **Kyun:** Probid 30 Nov (Strong screenshots + video).
- **Updated:** training models (skipped, migration 0011), serializers (SkipSerializer, extra_exercises), services (set_skipped, exercise_details kind/added/duration), views (me/workouts/exercises/, sync skipped); tests test_add_skip_exercise.py, test_exercise_details_i59.py; exercise_details.dart, exercise_picker.dart (naya), workout_model / workout_screen / workout_edit / train_history / train_model, cp_logs_detail.dart, library/exercises/edit_screen.dart; WORK-TRACKER 59a–59c

## 2026-11-27 · Exercise details like Strong, guide clean-up, Reset workout
- **Pehle:** Exercise details me grey tabs (Overview / History / Records), swipe nahi; guide me Details alag card ("Video / picture" row samet), neeche khaali; video (YouTube) upar stretch par cards se alag ho jaata; Edit / Log yesterday me sab shuru se karne ka option nahi.
- **Ab:** Exercise details = ← naam, tab row ABOUT · HISTORY · CHARTS · RECORDS (underline), pages ungli ke saath slide (TabBarView, har page keep-alive, kuch pop nahi hota). About: badi picture (ya muscles figure) + play, Instructions 2 ke baad MORE, Body part, Also works, Category, Level, Form cues, Your numbers. History: sessions ya "Not done yet". Charts: Best set (est. 1RM), max weight, Total volume, Best set (reps) line charts. Records: Estimated 1RM, Max weight, Max volume + 1–12 reps table (best performance + Brzycki estimate). Guide: Today's target ke andar hi muscle group / equipment / level / you log; Muscles card target ke baad, figure bada; clamping scroll (video aur cards saath). Edit today / Edit yesterday / Log yesterday: top bar me Reset (poochta hai).
- **Kyun:** Probid 27 Nov (Strong screenshots).
- **Updated:** training/services.py (series, by_reps), tests/test_exercise_details_i59.py; exercise_details.dart (rewrite), train_parts.dart (_GuidePage), workout_edit.dart (_reset); WORK-TRACKER 53zo

## 2026-11-26 (2) · Exercise details: Overview / History / Records (tracker I)
- **Pehle:** exercise ka koi apna page nahi tha; logger ka naam sirf "How to do it" kholta tha; bodyweight set par sirf "BW", rest me planned nahi dikhta tha; client workout detail me cardio BPM target nahi.
- **Ab:** Exercise details page (3 tabs): Overview (times done, total reps / volume, last time, Watch how to do it, steps, form cues), History (har session: date, sets, volume, rest), Records (heaviest, best e1RM, best session volume, har weight par most reps, dates ke saath). Logger me naam aur ⋯ "History & records", Train ki exercise list, Workout history ka exercise naam se khulta hai. Admin/trainer: client profile → workout → exercise naam = wahi page, wahi numbers. Workout detail (client + staff) me "BW (72 kg)", rest "1:45 · planned 2:00", cardio "112 bpm (target 120–140)".
- **Kyun:** Probid 26 Nov (tracker I57–I59).
- **Updated:** training/services.py (exercise_sessions, exercise_session_rows, exercise_details), views.py (me/workouts/exercise-details/, clients/<id>/workouts/exercise-details/ + exercise-history/), serializers.py (body_kg), tests/test_exercise_details_i59.py; exercise_details.dart (new), workout_screen.dart, train_screen.dart, train_history.dart, train_model.dart, cp_logs_detail.dart

## 2026-11-26 · Delete a logged workout, rest sheet on tick, Next up card
- **Pehle:** galti se log hua workout hatane ka koi tareeka nahi tha; logger me set tick karne par rest sheet nahi khulti thi (sirf line par timer); Edit / Log yesterday me tick par kuch nahi; rest sheet ka Next up ek saadi grey line.
- **Ab:** Edit workout (aaj / kal) ke top bar me laal trash: "Delete this workout?" (centred confirm) → workout history se hat-ta, din phir not done; jo tha wo ek version me rehta hai (audit), coach activity me dikhta hai. Logger me tick par rest sheet neeche se upar aati hai (upar ka chhota timer bhi rehta hai). Edit / Log yesterday me tick par "Rest after set" sheet Next up ke saath. Next up ab card: exercise number, naam, "Set 2 of 4 · 60 kg × 8".
- **Kyun:** Probid 26 Nov.
- **Updated:** training/services.py (remove_workout), views.py (POST me/workouts/<id>/remove/), tests/test_workout_edit_h.py; workout_edit.dart, workout_model.dart (nextCard, tick opens rest), workout_screen.dart (_nextCard), train_history.dart; WORK-TRACKER 53zn

## 2026-11-20 · Reset to master fix, no 401s on load, workout names, Train strip, bell page
- **Pehle:** Reset to master pehli baar 500 deta tha, doosri baar chal jaata; page load par console me laal 401; Log yesterday me aakhri set delete karne par exercise hi chali jaati; logger ⋯ me Past workouts; plan day ka naam khaali ho to Train / Home par workout ka naam nahi; Train strip Food se alag; Home bell sheet kholta tha.
- **Ab:** reset_to_master ek transaction me (aadha kaam nahi), notification queue ki galti save ko 500 nahi banati; khatam hua access token request se pehle refresh; exercise 0 sets ke saath rehti hai (ADD SET); Past workouts option hataya; khaali naam ho to day ki muscle groups ("Chest & Back") naam banti hain (ProgramDay.title); Train strip Food jaisi ("Today", 18 px marks); Home bell → Notifications page (/more/notifications?from=home, Back → Home).
- **Kyun:** Probid 20 Nov.
- **Updated:** training/services.py, models.py, views.py, activity/dashboard.py, notifications/services.py, tests/test_reset_to_master.py; api_client.dart, workout_edit.dart, workout_screen.dart, train_screen.dart, home_screen.dart, more_screen.dart, router.dart; WORK-TRACKER 53zm

## 2026-11-19 (5) · Quick add card, Log food list section, This week card
- **Pehle:** Quick add ke boxes grey aur saade; search bar aur tabs list card ke bahar, list card ke side margin; This week card me patli bars, rangeen din box aur do summary lines.
- **Ab:** Quick add card naya (header band, rangeen boxes, Off-plan row, blue Quick add). Phone par foods ek full-width section (header, search, tabs andar). This week: tile header, gol track bars, chuna din kaala gola, ek line din ki.
- **Kyun:** Probid 19 Nov.
- **Updated:** food_log_screen.dart (_exCard, _boxes, _foodSection, _listCard bare), food_parts.dart (NumStepper spread: gol buttons, 18 number), food_screen.dart (_weekCard); WORK-TRACKER 53zh–53zj

## 2026-11-19 (4) · Start sheet numbers, Food meal cards, Today's calories sheet, Log food cards
- **Pehle:** Start sheet me exercise ka pehla letter; Food meal cards saade (ek grey line me macros); calories sheet me 7 chhote tiles aur neeche do lambi lines; Log food ke cards saade.
- **Ab:** Start sheet me 1, 2, 3, 4. Meal card: tile, time · kcal, macro chips, food dots. Calories sheet: Eaten / Left bade, bar, Target / Still ahead, macros card, info box. Log food: tiles aur saaf headers.
- **Kyun:** Probid 19 Nov.
- **Updated:** workout_screen.dart, food_screen.dart, food_sheets.dart (showCaloriesSheet), food_log_screen.dart; WORK-TRACKER 53zd–53zg

## 2026-11-19 (3) · Edit / Log workout page like the logger, rest in workout history, Start sheet over Train
- **Pehle:** Edit / kal ka Log page par set number toggle tha, ⋯ aur volume chip, sound nahi, khali set par toast, bar shadow list ke neeche chhup jaata, rest nahi tha. Workout history me rest nahi, refresh par kuch nahi dikhta, kal ka workout edit karne ka rasta nahi. Back pages par title back arrow ke bahut paas. Start workout sheet ke peeche safed screen. Food din stats card lamba.
- **Ab:** Edit page: set number menu (set type + ?, rest after this set, delete), focus metric chip (logger jaisa, exercise-prefs me save), WorkoutFeel sound, khali tick / PREVIOUS par vibrate + shake, rest line + rest sheet (RestStepper), rest_actual save. Workout history: set ke neeche rest, pull to refresh skeleton, kal ke workout par ⋯ Edit this workout. CaPinned: Back wale page 10 px neeche se shuru. Start sheet: panel see-through, Train + tabs peeche dim, GlobalKey se wahi screen logger banti hai. HistStats 2×2 chhota.
- **Kyun:** Probid 19 Nov.
- **Updated:** logger_menus.dart (new: loggerPopover, loggerMi, loggerTip, LoggerPopoverPlace, RestStepper, loggerKindInfo), workout_screen.dart, workout_edit.dart, train_history.dart, app_shell.dart (_WorkoutPanelHost preview), core/widgets/client.dart (CaPinned _bodyTop); WORK-TRACKER 53y–53zc

## 2026-11-19 (2) · Food / Water / Check-in history pages, colourful Workout history, centre confirms, crash fix
- **Pehle:** Workout history saada (sirf grey), loading par spinner; har confirm neeche sheet; Progress → History me Weight tab par crash (debug); Food ki history nahi thi; Water history sheet; Check-ins page par "Past check-ins" card; Food ke neeche "Ate something else"; sab history pages ka naam "History".
- **Ab:** Workout history / workout page rangeen tiles + pills + skeleton. Discard / not ticked / photo delete confirm phone par beech me dialog. CaPinned scroll update layout ke dauran agle frame me (crash gaya). Food history (/food/history + /food/history/<date>), Water history page (/food/water), Check-in history page (/checkins/history, Weekly / Daily swipe). Past check-ins card aur "Ate something else" hataye. Naam: Workout history, Food history, Water history, Check-in history, All history (Progress). Stats saade: Food history averages, din page macros, Check-in history totals ek white card me; Check-in aur All history ke list items alag cards, bade icons. Phir stats thode ache (HistStats: rangeen icon, number, target bar) aur All history me meal item Food history jaisa.
- **Kyun:** Probid 19 Nov.
- **Updated:** core/widgets/client.dart (CaPinned), overlays.dart (showAppModal / confirmAction center), train_history.dart (HistPill, histTile, histPage, HistSkeleton), food_history.dart (new), checkins_history.dart (new), water.dart (WaterHistoryScreen), food_screen, home_screen, checkins_screen, progress_pages, progress_sheets, workout_edit, router; backend checkins/progress.py (meal entry kcal / protein / carbs / fat / logged / planned / foods); api-endpoints, WORK-TRACKER 53o–53x


### 2026-11-19 · Brand — dark-theme logo (white letters)
- **Pehle:** Sirf ek logo tha (kaale letters). Black screen par letters gayab ho jaate the.
- **Ab:** `assets/logo_dark.svg` (same logo, letters white) add hua. `TwvLogo` widget theme ke hisaab se light/dark logo chunta hai; sidebar, auth frame aur About me use hua. Dark theme abhi park hai, isliye abhi light logo hi dikhta hai.
- **Kyun:** Probid: dark theme ke liye logo chahiye.
- **Updated:** app/assets/logo_dark.svg, app/pubspec.yaml, app/lib/core/widgets/twv_logo.dart, app_shell.dart, auth_frame.dart, about_screen.dart


## 2026-11-19 · Strong Edit workout page, Workout History pages, sliding tabs
- **Pehle:** Edit / log workout ek sheet tha (REST column, Save button neeche); History ek sheet; progress history ka poora din ek sheet me; swipe tabs ek dum badal jaate; bar buttons sirf text; Home ki ghanti box me.
- **Ab:** Edit workout / Log workout poora page: X (discard confirm) aur ✓ (save), SET · PREVIOUS · KG · REPS · ✓ rows, tick = hari row, sirf tick sets save; aaj aur kal edit, kal ka log. Train → "History" page (Strong cards) aur workout page (sets, 1RM, Personal best), Perform again nahi. Progress → History Strong bar, har log alag (workout page, baaki sheet). Swipe tabs slide (CaSwipe). Bar buttons halka background, 32 high. Home ghanti bina box.
- **Kyun:** Probid 19 Nov, Strong screenshots.
- **Updated:** workout_edit.dart (page), train_history.dart (new), train_screen, train_parts (old sheet hataya), train_model, router (/train/history, /train/history/<id>), client.dart (CaSwipe, CaBarText), progress pages / sheets / parts / model, checkins_screen, habits_screen, home_screen; backend training views (GET edit, last_performance before/exclude), serializers (row summary / volume / prs / started_at), checkins/progress.py (workout id), tests; api-endpoints, WORK-TRACKER

## 2026-11-18 · Edit sirf kal ka; History detail Strong jaisa; chhote buttons
- **Pehle:** History se koi bhi purana workout edit ho sakta tha, aaj ka bhi Train par Edit; past day par bade full-width buttons.
- **Ab:** Edit / Log sirf kal ka (Train strip me kal); backend bhi kal se purana edit 400 deta. History ka workout detail: stats line (time, volume, PR, effort) + har exercise ke sets seedhi rows. Past day buttons chhote, ek row me (Back to today left, Edit / Log right).
- **Kyun:** Probid 18 Nov: "sirf yesterday ka edit", "btns chote ho", Food jaisa.
- **Updated:** train_parts.dart, train_screen.dart, training/views.py, tests/test_workout_edit_h.py, WORK-TRACKER

## 2026-11-18 · Workout edit (H), kal ka workout, tray notification, Library Saved hataya
- **Pehle:** Finish hua workout badal nahi sakte the; kal chhoota workout baad me log nahi hota tha; app khula ho to push sirf in-app toast; Library me "Saved" filter + bookmark.
- **Ab:** Train / History se "Edit workout" sheet: start-end time, sets, KG/reps, set type, rest; save par nayi version (`WorkoutEdit`, purani values rakhi) aur duration / volume / sets dobara. Kal ka chhoota workout "Log this workout" se (sirf kal). Coach ko workout detail me "Edited · version N" + changes. App khula ho to Android tray notification bhi (tap → wahi page), iOS foreground banner. Library se Saved hataya.
- **Kyun:** Probid 18 Nov: H complete karo; tray notification haan; Saved ki need nahi.
- **Updated:** backend/apps/training (models, migration 0010, services, serializers, views), tests/test_workout_edit_h.py, app train/workout_edit.dart, train_screen, train_parts, cp_logs_detail, library, core/live, core/push, main.dart, docs/architecture/api-endpoints.md, data-model.md, WORK-TRACKER

## 2026-11-18 · Chhote swipe tabs, empty states, Library / PDF / article, sheet close
- **Pehle:** Tabs poori width ke, swipe nahi; Food log khali par sirf ek line; Library me Try chips, "note from ..." text, "by ..." line; PDF me Download / Save for later, bada Mark as done; article plain text; sheet upar tap se band hote waqt thoda upar jump karta tha; Mark all read icon tha.
- **Ab:** Tabs text jitne chhote + left/right swipe (CaSwipe: Habits, Check-ins history, Food, Food log, Progress). Food / Food log par CaEmpty. Library me sirf note icon, no source line, Try nahi. PDF pages swipe (PageView), Download / Save for later commented out, chhota Mark as done. Article: headings, bullets, steps, quote, bold/italic. Sheet seedha neeche band (trackSheet tab bar ko sheet jaane ke baad wapas laata). Mark all read text button.
- **Ab (2):** Scroll par top bar ke neeche shadow, bada title bar me chhota title ban jaata (CaPinned scroll sunta, CaTopBar `title`). Status bar ka gap shell ki jagah har page (router `_statusSafe`): Home par jaate waqt purana page upar nahi khisakta. Bada title scroll ke saath khud upar khisak kar chhota hota aur bar me left me ruk jaata (CaPinned moving title). Shadow sirf title poora bar me aane ke baad, sirf neeche. Title 29 / w600 (Strong), bar me 19; Android edge stretch in pages par band (title katta tha). Library chhoti list bhi scroll, rows chhote. Logger set type ? = beech me card + X. Bar me "+ Log food" / "+ Log weight" naam ke saath (CaBarText icon); title icons ke theek neeche (page bar ke 14 px andar se shuru, bar rest par saaf). Train exercise list phone par edge to edge, sirf lines (CaBleed). Notifications / Library list phone par edge to edge (CaBleed), andar ki padding pehle jaisi.
- **Kyun:** Probid (18 Nov), Strong jaisa feel.
- **Updated:** core/widgets/client.dart, core/theme/metrics.dart (AppShadows.topBar), app/router.dart, app_shell.dart, overlays.dart, more / habits / food / food log / progress / check-ins / library screens, library_sheet.dart, library_model.dart, docs/WORK-TRACKER.md (52s–52z)

## 2026-11-18 · Strong-style page headers on the phone
- **Pehle:** Har page ka title + buttons upar fixed header me; bell / gear dabbe (border) wale buttons.
- **Ab:** Phone par upar sirf top bar: Back (andar ke pages) aur bina box wale icons, tap par gol splash (CaTopBar, CaBarIcon, CaIconBtn plain, ChBell plain). Bada title (CaPageTitle) content ke andar, scroll ke saath upar jaata. Train History, Food Log food, Progress past logs / Log weight, Notifications Mark all read icons ban gaye. Web pehle jaisa. Logger dispose me context nahi.
- **Kyun:** Probid (18 Nov), Strong ke History / Exercises screenshots ke saath.
- **Updated:** core/widgets/client.dart, more_screen.dart, home_parts.dart (ChBell), train / food / progress / habits / checkins / library / about screens, workout_screen.dart.

## 2026-11-18 · Home / Train card rows, workout bar only on tabs, Add card ticks, refresh skeleton
- **Pehle:** Workout ka chhota bar har page par. Train / Home par button akela row me, left khali. Home par "+ 1 more · See all". Check-ins default card Add card sheet me unticked aur drag list me nahi. Refresh par sirf ghoomta icon. Tab jaldi badalne par debug me "used after being disposed".
- **Ab:** Bar sirf main tabs par (andar ke page par sirf panel khula ho tab). Train: progress left, button right. Home: "See all in Train" left, button right. Add card sheet me har card, jo Home par hai wo ticked, tap se on / off; Check-ins "(default)". Notifications refresh par upar skeleton rows. `SafeNotifier` (core/safe_notifier.dart) sab feature controllers ka base.
- **Kyun:** Probid (18 Nov) phone test.
- **Updated:** app_shell.dart, train_screen.dart, home_screen.dart, more_screen.dart, core/safe_notifier.dart, sab `extends ChangeNotifier` controllers.

## 2026-11-18 · Tabs slide, workout notification after app close, logger toast, Train / Home buttons
- **Pehle:** Tab badalne par page ek dum badal jaata (go_router ki key sab tabs ke liye ek, isliye transition hi nahi). App swipe karke band karne ke baad notification shade se hatao to wapas nahi aati (Dart engine screen ke saath band). Logger me toast bahut upar. Rate baaki workout ka bar neeche rehta. Day card par equipment pin icon ke saath. Start workout button full width. Home / Train ke right wale text beech me.
- **Ab:** Page key = matchedLocation; tabs order ke hisaab se left / right slide (320 ms), purana tab doosri taraf jaata. MainActivity cached FlutterEngine (screen band hone par engine nahi marta), workout service process ko zinda rakhti, to har second wala notification check chalta rehta. Logger panel khula ho to toast WorkoutPanel.lift par. Finished workout ka bar nahi. Dumbbell icon. Button right, text jitna. Right text FlexFit.tight. Coach ke meal / exercise drawer ka heading ‹ › ke saath badalta (showAppDrawer `at` + `titleAt`).
- **Kyun:** Probid (18 Nov) phone test.
- **Updated:** app/lib/app/router.dart, app/android/.../MainActivity.kt, app_shell.dart (_WorkoutPanelHost), workout_screen.dart, train_screen.dart, home_screen.dart, trainer_profile_tabs.dart, core/widgets/overlays.dart, cp_plans_parts.dart.

## 2026-11-18 · No grey error box when the session is missing
- **Pehle:** App start / sign out ke beech ek frame me `session.me` khaali hota to AppShell crash karke grey box dikhata (phone log 10:52).
- **Ab:** Us frame me plain background page; agle frame me sahi page.
- **Kyun:** Phone test log (18 Nov).
- **Updated:** app/lib/app/shell/app_shell.dart (`_build`).

## 2026-11-18 · Phone page transitions; loading skeletons
- **Pehle:** Har page ek saath fade + halka upar aata; phone par andar ke page (jaise More → Notifications) ek dum khulte, Back par bhi. Load hote waqt Home / More beech me ghoomta spinner; Notifications har baar khaali spinner se shuru.
- **Ab:** Phone: andar ka page right se slide hota (320 ms), neeche wala page chauthai left jaata; Back par ulta (260 ms); tabs ke beech chhota fade. Tablet / web pehle jaisa. Animations band ho to kuch nahi hilta. Load ke waqt skeleton (saans lete grey shapes): Home ka hero + week strip + cards, More, Notifications / My activity ki rows. Notifications ki pichli list cache se turant dikhti, nayi aate hi badal jaati.
- **Kyun:** Probid (18 Nov): "mobile me aaram se left ya right se aate hai... notification page attakta hai... skeleton daal sakte hai".
- **Updated:** app/lib/app/router.dart (`_page`), core/theme (Motion.page / pageBack, AppShadows.pageEdge, AppColors.skelBase / skelHi), core/widgets/skeleton.dart (new), client home_screen, more_screen, more_model (notifications cache).

## 2026-11-17 · Logger: Finish with unfinished sets (Strong); today's workout fully discard / restart after Log more sets
- **Pehle:** Finish par untick sets seedhe skipped save hote. "Log more sets" wale workout me Cancel sirf naye sets hatata ("Discard added sets") aur Restart sab sets untick karta par pehle ka finished hissa server par reh jaata.
- **Ab:** Finish par agar untick sets me values hain (likhi ya box me dikh rahi): Strong jaisa "Complete unfinished sets" (sab tick, jaisa dikh raha), "Discard unfinished sets" (sirf ticked save), "Cancel"; teen button upar-neeche. Log more sets (sirf aaj ka): Cancel sheet me "Discard whole workout" bhi (`POST discard {"all": true}`), aur Restart pura workout naya karta (`POST restart {"fresh": true}`: reopened_at, segments, time saaf; Undo nahi). Kal / pichle din ka workout logger me khulta hi nahi, isliye wahan discard / restart nahi.
- **Kyun:** Probid (17 Nov, Strong screenshot): "aaj ya abhi ka discard kar sakte, kal ka discard and restart nahi". Saath me: app exit sheet par workout chal raha ho to Resume button nahi, sirf bold line "Your workout is still running. It keeps running after you exit."
- **Updated:** workout_model (openValid, completeOpen, restart fresh, discard all), workout_screen (_askFinish, _askCancel, _askRestart, _ask stacks 3 buttons), backend training views discard / restart, tests/test_client_train.py.

## 2026-11-17 · Logger: [F] in Previous, closed bar like Strong, tap splash; Home notifications open and read
- **Pehle:** Pichla set failure tha to PREVIOUS me fiki "(F)" (aksar dikhta hi nahi tha). "Still working out?" par Keep going ke baad "Timer keeps running" toast aata. Neeche ka band logger bar left me naam + "time · exercise", rest right me. Set number / Previous par tap ka koi feel nahi; Previous khaali ya pehle se bhara ho to tap kuch nahi karta. Home ki notification sheet me tap: kuch notification kahin nahi jaate aur read nahi hote.
- **Ab:** PREVIOUS me Strong jaisa lal "[F]" ("30 × 9 [F]"). Keep going ke baad koi toast nahi. Band bar Strong jaisa: din ka naam beech me, neeche workout time beech me; rest chal raha ho to rest time usi time ke paas, neeche patli progress line. Set number aur Previous par tap par splash; Previous khaali ho, pehle se use ho chuka ho ya set ticked ho to splash ke saath shake + refuse feel. Home notification (sheet aur web panel) par tap: turant read (unread count ghatta), sheet band, aur uska page khulta (data.route, warna event se: check-in, train, food / water, habits, progress, library; baaki My notifications).
- **Kyun:** Probid (17 Nov, Strong screenshots).
- **Updated:** workout_model (prevFail, keepGoing), workout_screen (Previous, set cell, _shaking, _splash), app_shell `_PanelHead`, home_model (HomeNotice.id, readOne), home_sheets (openNotice, noticeRoute), home_screen.

## 2026-11-17 · Rest: WWE bell on media volume, Strong rest bar, notification stays, rest picker
- **Pehle:** Rest khatam hone ki ghanti notification volume par bajti aur bahut tez thi. Rest chalte waqt set ke neeche chhoti rest line thi. App bahar ho aur notification hata do to app kholne tak wapas nahi aata (Android app ko freeze kar deta). Plan builder aur exercise edit drawer me Rest / warm-up / drop rest number type karke ya +/- se set hota.
- **Ab:** Ghanti Probid ki WWE ring bell (`rest_over.mp3`), media volume par, 70%, dusre gaane band nahi karti. Rest chalte waqt set ke neeche Strong jaisa poori width ka neela bar, andar time, bar ghatta jaata hai. Workout chalte waqt Android foreground service (notification ke saath) chalti hai, isliye app bahar bhi timer chalta rehta aur hataya hua notification turant wapas aata hai; workout khatam / band par service band. Rest, warm-up rest aur drop rest ab box par tap karke do wheel se chunte: minutes (0–5) aur seconds (5 ke step), warm-up / drop me "Same as Rest" bhi.
- **Kyun:** Probid (17 Nov, screenshots + mp3).
- **Updated:** workout_feel.dart, workout_screen.dart (`_restRow`), core/live/live_notice_io.dart, AndroidManifest.xml (FGS specialUse), core/widgets/rest_picker.dart (new), cp_plans_edit.dart, builder_sheets.dart, test/rest_picker_test.dart · Baad me: exercises ke beech ka rest.

## 2026-11-17 · Coach sees when the client changed a rest
- **Pehle:** Coach ki workout detail me sirf "rest 1:45 / 2:00" (asli rest / timer) dikhta; timer client ne badla ya coach ka tha, pata nahi chalta. Rest Off kiya to timer save hi nahi hota.
- **Ab:** Har set ke saath server coach ka plan wala rest bhejta hai (`rest_coach`, set type ke hisaab se: working / warm-up / drop). Client ne timer badla ho to coach ko dikhta hai: "rest 0:58 · rest changed 2:00 → 1:00" (Off kiya to "→ off"). Tick par set ka timer hamesha save (0 = off). Lock waisa hi: coach lock lagaye to client badal nahi sakta, warna badal sakta hai aur coach ko dikhta hai.
- **Kyun:** Probid, lock card par jawab (17 Nov): "coach ko pata chal jaega na... pehle kitna rakha aur usne kitna kiya change".
- **Updated:** backend SetLogSerializer (`rest_coach`), tests/test_rest_g.py, cp_logs_detail (rest text), workout_model (tick saves restPlanned) · D-90

## 2026-11-17 · Home: card order only on this device; Check-ins default card; coach note cards
- **Pehle:** Edit home ka card order server par (`PATCH me/home/layout/`, D-87) save hota, har device par same. Check-ins card hata do to bhi due hone par wapas aata, par kahin likha nahi tha kyun. Trainer note card plain text tha.
- **Ab:** Card order sirf us phone / browser par save (shared_preferences, client ke hisaab se); database me nahi jaata (toast: "Home saved · Your changes are done"). Edit home me peela note: Check-ins default card hai, hata do to bhi check-in due hone par upar wapas aata hai aur bharne ke baad chhup jaata hai; Home par aisa card "Default card · shows while a check-in is due" dikhata hai. Train ka "Note from coach" aur Home ka coach note: avatar + naam + "Your coach", peela tag (For this workout / Note for you), note ek chat bubble me.
- **Kyun:** Probid (17 Nov).
- **Updated:** home_model (`saveLayout`, `_withLayout`), home_screen (editor note, check-in card line, `_coach`), train_screen (`_note`) · D-87 layout ab device par

## 2026-11-17 · Finish = saved; rate it later from Train; panel swipe no longer sticks
- **Pehle:** Notification se Finish karne par Congratulations page bina background ke Home ke upar dikhta; neeche jaane par chhota bar timer chalate hue rehta. Offline shuru hua workout tab tak save nahi hota jab tak Send na karo. Effort / note baad me dene ka koi raasta nahi tha. Panel upar khinchte waqt kabhi beech me atak jaata aur tab bar aadha neeche chala jaata (chhota bar drag ke beech tree se hat jaata tha, drag kho jaata).
- **Ab:** Panel hamesha opaque (white). Finish karte hi workout save + timer band (offline wala bhi turant sync). Congratulations page se neeche jao to chhota bar "Finished · 1:16:25 · rate it for Aman" dikhata hai (ghadi ruki hui) jab tak Send na karo; Send ke baad neeche jaane par band. Train ke aaj ke card par, jab tak effort nahi gaya, "Tell Aman how hard it was · **Rate it**" → wahi Congratulations page (`?review=<id>`, server se). Chhota bar poore drag me tree me rehta hai, drag cancel par panel kisi ek side settle hota hai.
- **Kyun:** Probid phone screenshots (17 Nov).
- **Updated:** app_shell (`_shown`, opaque panel, head always built, drag cancel, finished head), workout_screen (`review`, `_boot` keeps the finished workout, back collapses), workout_model (`_openReview`, finish syncs offline, `saved` notifier), train_screen (`_rate`), router

## 2026-11-17 · Set menu stays on the screen
- **Pehle:** Set number ka menu hamesha set ke neeche khulta; neeche ke set par aadha screen ke bahar chala jaata.
- **Ab:** Neeche jagah ho to neeche, nahi to upar khulta hai aur uska neeche wala kinara set number ke paas rehta hai; hamesha screen (status bar / neeche ki patti) ke andar. Logger ke saare chhote menu (⋯ bhi) aise hi.
- **Kyun:** Probid (17 Nov).
- **Updated:** workout_screen (`_popover`, `_PopoverPlace`)

## 2026-11-17 · Rest: small timer in the top bar, 3 buzzes + ring bell
- **Pehle:** Rest chalte waqt top bar me neela bhara box (icon + time) aur set ki rest line par bada time + moti bharti line.
- **Ab:** Rest chalte waqt top bar me clock ke paas sirf rest ka time, uske neeche chhoti patli progress line. Set ki rest line hamesha patli, time chhota (bacha hua time). Aakhri 3, 2, 1 second par ek ek buzz (3 baar), khatam hone par ring bell (fight start jaisi) sound.
- **Phir:** neeche wale chhote bar (panel head) me bhi wahi: sirf time + patli line. Logger upar ho to status bar ke icons dark (pehle neeche wale Home page ke white icons lagte the, isliye time / network nahi dikhta) aur status bar ki height window se padhi jaati hai, logger uske neeche se shuru.
- **Kyun:** Probid (17 Nov).
- **Updated:** app_shell (`_PanelHead`, panel AnnotatedRegion, statusH), workout_screen (top bar chip, `_restRow`), workout_model (`_second`), workout_feel (`restCountdown`), assets/sounds/rest_over.wav

## 2026-11-17 · Workout notification like Strong; no rest sheet on tick
- **Pehle:** Set tick karte hi Rest timer sheet apne aap khulti thi. Notification har haal me exercise + Complete set dikhati (khali KG par bhi), sab sets ho jaane par sirf "Every set is done. Finish when you are ready" bina button.
- **Ab:** Tick par rest sirf set ki line par chalta hai; sheet line / chip tap se hi. Notification: (1) set ke box khali (na value, na placeholder) → "Add values to mark as complete (1 of 3)" + **Open**; (2) exercise poora → agla exercise apne aap; (3) aakhri exercise ho gaya par pehle wale me set baaki → us exercise ka naam + "2 sets are not done yet. Open this exercise to finish them" + **Open** (logger khulta aur us set tak scroll); (4) sab sets done → "Workout finished" + workout naam + **Finish workout** (logger khulta, "Finish workout?" poochta) / **Return to workout**.
- **Kyun:** Probid, Strong notification screenshots (17 Nov).
- **Updated:** workout_model (`_notice`, `_action` open / finish / back, `askFinish`, `showEx`, tick → rest open:false), workout_screen (`_onW`), core/live (actions list, showsUserInterface)

## 2026-11-17 · Logger = one Strong-like panel; sounds; tick shake; notification sound
- **Pehle:** Phone par logger ek alag full-screen sheet (`/workout` root route) tha: status bar ke andar chala jaata, band hone par mini bar ki jagah alag bottom sheet dikhti, neeche khinchne par band ho jaata. Notification bina sound. Set tick / rest skip par koi sound nahi. Khali KG par bhi tick ho jaata (0 save).
- **Ab:** Phone (client) par logger ek hi panel hai jo shell ke andar page aur tab bar ke beech rehta hai. Neeche = sirf uska head (naam, clock · exercise, rest chip) tab bar ke theek upar; head ya app bar pakad ke ungli ke saath upar / neeche (aadhe se aage ya tez swipe = wahi side, warna wapas). Upar jaate hue tab bar neeche khisakta, logger ka page status bar ke neeche se shuru; neeche jaate hue page tab bar ke peeche chala jaata aur app bar wala hissa head ban jaata. Panel band nahi hota, sirf Finish / Discard / Cancel se jaata. Tablet / web par pehle jaisa (`/train/workout` + mini bar). Sounds (Strong jaisa, `assets/sounds`): set tick, rest skip, rest delete (Off) = skip wali sound, rest khatam. KG (ya koi box) khali aur placeholder nahi to tick button hilta (shake) + buzz, set tick nahi hota; bodyweight set ka khali KG chalta hai; notification ka Complete set bhi yahi rule. Notification naya channel `workout_sound`: dikhte waqt ek baar phone ki notification sound (start, swipe ke baad wapas), har second ke update chup.
- **Kyun:** Probid, Strong screenshots (17 Nov): "ek hi panel... bottom nav ke peeche... sound aana chahiye... kg empty ho to tick shake".
- **Updated:** app_shell (`_WorkoutPanelHost`, `_PanelHead`), router (/workout hata, phone redirect → panel), workout_screen (`WorkoutPanel`, openWorkout, `_tryTick` shake), workout_model (`canTick`, sounds), workout_feel (audioplayers), core/live (`workout_sound`), pubspec (audioplayers, assets/sounds), train/home/back_nav · Decision D-89

## 2026-11-17 · Workout logger looks like Strong
- **Pehle:** Logger ka page grey (caBg), isliye grey set boxes dikhte nahi the; done row ka hara bahut halka; boxes 34 high, mote font; app bar ke saath line, ⌄ ek box button; naam ke neeche clock; skip ke baad rest line par "rested 0:02"; keypad box me koi cursor nahi; logger page bina animation khulta / band hota; notification swipe se hat jaati thi.
- **Ab:** Page white, boxes grey (`logField`), done row poori width hari (`logDoneRow`) aur uski rest line usi hare row ke andar hari (chalte rest me hari progress + bada time). Boxes 30 high, font 16 regular, headers / naam halke, row spacing Strong jaisa. App bar white + neeche shadow, ⌄ plain arrow, rest timer grey square button. Naam ke neeche sirf Paused / Adding sets. Rest line par hamesha set ka rest (asli rest history me save hota hai). Box tap = value select (pehla key replace), phir blinking cursor. Mini bar se logger neeche se slide hoke khulta, ⌄ par neeche jaata. Notification swipe karne par kuch second me wapas aati hai, jab tak workout finish / discard na ho.
- **Kyun:** Probid, Strong screenshots (17 Nov).
- **Updated:** app workout_screen / workout_model, core/live (keep), router (_sheetPage), app_shell (mini bar push), theme colors (logField, logFieldHover, logDoneRow, logDoneTick) + shadows (barDown); docs WORK-TRACKER (H51a kal ka workout), status · Decision D-89

## 2026-11-17 · Migrate on a PC database that had the Oct-28 backup
- **Pehle:** Jis DB par Oct-28 wale purane migrations chal chuke the (training 0008_upload_names / 0009_logger_strong / 0010_rest_timers, checkins 0008–0009, clients 0008–0009), wahan `migrate` par "column set_type already exists" aata tha.
- **Ab:** training 0008, 0009 aur checkins 0010 sabse pehle `apps/common/oct28.py: undo_oct28` chalate hain: jo purana migration DB me record hai, uske columns / tables drop + row delete, phir naye migrations normal chalte hain. Baaki DB (live, naya) par kuch nahi karta.
- **Kyun:** Probid ke PC par migrate fail hua (17 Nov).
- **Phir (17 Nov):** cleanup ne `checkins_form.description` bhi hata diya tha jab checkins 0010 pehle se chal chuka tha → Home 500. Ab cleanup aisa column nahi hatata jiska naya migration chal chuka ho (`NEW_OWNER`), aur checkins 0011 missing `description` wapas banata hai. README daily commands: fetch + reset --hard + pull.
- **Updated:** backend/apps/common/oct28.py, training 0008 + 0009, checkins 0010 + 0011, README

## 2026-11-16 · Rest line under sets, no bottom rest bar
- **Pehle:** Sets ke beech rest line 24 px oonchi, chalte rest ki progress sirf chhote chip me; neeche REST bar (Pause / +15s / Skip) bhi dikhta tha; rest line tap = sirf edit; upar ka chip (rest band ho to) seedha 90 s rest shuru karta tha.
- **Ab:** Rest line 18 px, sets ke paas; chalte rest me poori line neeli bharti aur right se khali hoti hai. Neeche ka rest bar hata diya (upar chip + line + mini bar kaafi). Rest line tap: chal raha ho to rest sheet (−15 / Pause / +15, Edit, Reset, Skip), warna "Rest after set N" sheet (time badlo, Start now, Save). Upar chip: rest sheet, ya time chun ke Start. Swipe left: chalta rest = Skip, warna is set ka rest Off (Undo). Set row swipe = delete (pehle jaisa).
- **Kyun:** Probid, ph_g3_restrow.png par comment.
- **Updated:** app workout_screen.dart, workout_model.dart (restStart, restEdit) · Decision D-90

## 2026-11-16 · Rest timers (tracker G44–G50)
- **Pehle:** Har exercise ka ek hi rest, set type ya set ke hisaab se nahi; rest sirf neeche ka bar; planned / actual rest save nahi hota; sound / vibration ka setting nahi.
- **Ab:** Working / Warm-up / Drop rest (coach plan me, client exercise ⋯ → Rest timers, agle workouts ka default), har set ka apna rest (set menu, set ke neeche line, swipe = Off), coach "Lock rest", tick par Strong jaisi rest sheet (−15 / Pause / +15, Reset, Skip, X), restart ke baad bhi sahi, Android notification rest khatam par, history me rest 1:45 / 2:00, More me Workout sound & vibration.
- **Kyun:** Probid: "aage ka G ka kaam start kar do".
- **Updated:** backend training (models, migration 0009, serializers, services, views), tests/test_rest_g.py; app workout_model / workout_screen / workout_feel / train_model / train_parts, core/live, more_screen, app_shell, library builder sheets / model, cp_plans_edit, cp_logs_detail, app/test/rest_timers_test.dart, AndroidManifest; docs WORK-TRACKER, status, CURRENT · Decision D-90

## 2026-11-16 · Workout logger new (Strong-style), BPM for cardio, Edit exercise drawer draft
- **Pehle:** Logger ek exercise ek baar, −/+ steppers, timer logger khulte hi chalta aur Train chhodte hi rukta; cardio me km; Edit exercise drawer har key par peeche ka exercise badal deta tha.
- **Ab:** Saare exercises ek page par (SET · PREVIOUS · KG · REPS · ✓), Start sheet ke baad clock, ⌄ = mini bar (har page par, workout chalta rahe), Android notification (Complete set / Pause / Skip / +30s), phone keypad, placeholders neeche tak, Previous tap, W / D / F set types, focus metric, form video finish par, Cancel workout screen ke neeche pinned, Finish sheet me har exercise ke sets, Congratulations page. Cardio = BPM (coach Min / Max). Drawer draft, Done par hi apply, footer line hata di.
- **Kyun:** Probid, tracker F33–F43 (16 Nov screenshots).
- **Updated:** backend training (models, migration 0008, serializers, services, views, urls), checkins/progress.py, clients/account.py, tests test_logger_f.py + test_client_train.py; app workout_model / workout_screen / train_model / train_screen, core/live/*, app_shell (mini bar, revive), back_nav, library builder sheets / model, client plan drawer, cp_logs_detail, overlays (footerLine), app/test/exercise_drafts_test.dart; Android desugaring + notification receiver; docs WORK-TRACKER, status, CURRENT · Decision D-89

## 2026-11-04 · Fixed page headers, water unit, Up next, water history week
- **Pehle:** Client pages ka header content ke saath scroll ho jaata tha. Water sheet sirf ml me. Water history me khula week baaki weeks jaisa white, pehchaan nahi aata. Home "Up next" kabhi purana meal dikhata tha.
- **Ab:** Header (title, back, upar ke buttons) fixed, sirf content scroll (`CaPinned`, `pxPage(fixed:)`); Home ka hero waisa hi. Water sheet me L / ml switch (server par ml). Khula week halke neele panel + border, ghoomta chevron, tinted bar track. "Up next" = aaj ka pehla meal jo log / skip nahi hua, log / skip par hi badalta hai (koi timer nahi); app wapas kholne par reload.
- **Kyun:** Probid, 4 Nov list 4.
- **Updated:** app core/widgets/client.dart, client checkins, progress (+ pages), food, food_log, train, workout, habits, library, more, about, water, home (home_model upNextMeal); app/test/up_next_test.dart; docs/WORK-TRACKER.md

## 2026-11-04 · Logs from the active day, Habits / Coming up as Home cards, My foods delete
- **Pehle:** Client profile Logs me client ke join / start se pehle ke din bhi "Not sent" / "Missed" (sign-up approve se pehle ke din bhi). Habits aur Coming up Home par fixed. Copy yesterday hamesha, Log food button saath me. Client apna food delete nahi kar sakta tha. Library se delete hua food plan me chupchaap rehta tha, aur aisa plan save karne par error.
- **Ab:** Logs approve (ya team ke start) ke din se; habit / supplement assign ke din se. Habits aur Coming up Edit home me move / remove. Copy yesterday sirf jab kal kuch log ho. My foods par hold → Delete (Undo, logs safe). Builder me "Deleted from Foods".
- **Kyun:** Probid, 4 Nov list 3.
- **Updated:** backend clients/logs.py (client_start), habits/views.py (staff_log), checkins/client_page.py, nutrition/views.py (my foods destroy / restore), serializers.py (food_deleted), services.py (yesterday_logged), activity/dashboard.py (HOME_CARDS), migration clients 0009; tests/test_nov4_list3.py; app home, food, food_log, progress, meal_builder; docs/WORK-TRACKER.md

### 2026-11-04 · Daily check-in opens on today; form description; onboarding "4 of 12"
- **Pehle:** Kal ka daily na bheja ho to Check-ins page aur Home kal ka daily dikhate the, strip par aaj tap karne se aaj nahi khulta tha. Form ka koi description nahi. Onboarding "Finish later" sheet me ginti nahi. Home se Check-ins card hata diya to baaki check-in bhi nahi dikhta.
- **Ab:** Default hamesha aaj; kal sirf strip se. Builder me form Description, client card + form ke upar. Sheet: "You have completed X of Y questions", Continue / Save, do it later. Kuch baaki ho to Check-ins card Home par hamesha.
- **Kyun:** Probid, 4 Nov (E27 ka rule badla: kal wala default nahi).
- **Updated:** backend checkins/models.py (+0010), serializers.py, client_page.py, client_forms.py, views.py, activity/dashboard.py, pytest.ini, tests; app form_builder_screen, checkins_*, home_model/screen, setup_state/screen; docs/WORK-TRACKER.md

### 2026-11-04 · Check-ins card on Home, daily strip, onboarding card, no-plan Food, water reminder (E35–E44, A11–A15)
- **Pehle:** Home par sirf daily check-in card. Check-ins par sirf aaj/kal ka daily, koi strip nahi; purana daily bhi edit ho sakta tha (sirf "same day sent" rule). Adhoora onboarding kahin nahi dikhta tha; reminder sirf active clients ko, sirf 9 am, route /welcome. Bina meal plan Log food khulta tha, Quick add / Other time chalte the; Home par "Rest and recover". Water reminder roz same "1 L behind", meal plan ka goal.
- **Ab:** Home "Check-ins" card: Onboarding (adhoora ho to), Daily, Weekly rows, done state. Check-ins par Onboarding card, daily card me week strip, aaj/kal hi bhar/badal sakte, purane din view only. Stat cards barabar height. Sawal ka Description / subtitle client ko dikhta hai. Bina plan: Log food button nahi, meal me add / Quick add / Other time band ("Your plan is not created yet"), Home par "Plan not assigned yet". Onboarding reminder pending clients ko bhi, har 15 min check, /setup. Water reminder Water card ka goal, asli progress, 1 ghante me log kiya to nahi, tap = Food water sheet.
- **Kyun:** Probid, WORK-TRACKER 4 Nov (E35–E44, A11–A15).
- **Updated:** backend activity/dashboard.py, checkins/client_page.py, views.py, clients/onboarding.py, notifications/reminders.py, config beat; tests test_onboarding_pending.py, test_water_reminder.py, test_client_checkins.py; app home, checkins_*, food_screen, food_log_screen, habits_sheets, forms_common, setup_screen, router; docs/WORK-TRACKER.md

### 2026-11-03 · Check-ins: schedule, daily open next day, only coach questions (E)
- **Pehle:** Weekly har Sunday 6 pm (calendar week), pehle bhi bhar sakte the, 9 am ek reminder. Daily sirf aaj. Daily me app ka apna "Anything else?" note aur water line; multiple choice / Other daily me nahi. Live daily/weekly form `-updated_at` se (autosave se badal jaata tha). Past check-ins me kala scrollbar. Measurements − / + se. Back button box wala.
- **Ab:** Weekly client ke schedule ke din se (default Sunday 6 pm), 3 din khula, 10/2/7 reminder, phir Missed; due date par save. Daily usi din ka, agle din tak khula. Sirf coach ke sawal, har type ka sahi input. Live form = sabse naya published. Measurements plain box + history. Adhoora check-in chhodne par Save / Discard. Sent page aur past detail me saaf Q&A. Back = plain ← arrow.
- **Kyun:** Probid, WORK-TRACKER E23–E34 (3 Nov).
- **Updated:** backend apps/checkins/schedule.py (naya), client_page.py, library.py (live_form), services.py, views.py, notifications/reminders.py, config beat, activity/dashboard.py, clients/account.py, overview.py; tests; app checkins_*, progress_sheets/parts, home, more, core/widgets/client.dart (CaBackBtn); docs/WORK-TRACKER.md

### 2026-11-03 · Progress stats, More rows, notification delete, trainer sheet (D)
- **Pehle:** Progress ke stat tiles me sirf number (Workouts samajh nahi aata tha). More → Account me Notifications, Notification settings, Units & preferences rows. Notification sheet me Delete. Trainer Details sheet sirf naam + plan rows, photo nahi.
- **Ab:** Tiles me value + matlab wali line (since start / this week X of Y / heaviest set). Account me sirf Privacy & data, My activity, Help & about (notification settings bell → gear se). Notification delete hata, sirf Mark as unread. Trainer sheet: photo left, naam/since/program/speciality right; neeche About, experience, languages, social, certificates (trainer ki visibility ke hisaab se) aur Your plan.
- **Kyun:** Probid, WORK-TRACKER D19–D22.
- **Updated:** app progress_screen, more_screen, more_sheets; backend apps/clients/account.py (coach card), tests/test_client_more.py; docs/WORK-TRACKER.md

### 2026-11-03 · Weekly adherence = poora plan; Home cards (C)
- **Pehle:** Home "Weekly adherence" sirf daily check-in ginta tha (Mon→aaj). Coach ka adherence pichhle 7 din ke workouts + meals se. Habit row me water "+250 ml", tick habit / supplement bina confirm. Food card me "Log food" sheet aur Ate it Home se hi log karta tha.
- **Ab:** Ek rule (`metrics.plan_adherence`): workouts + meals + daily check-in + habits, plan vs kiya, har item barabar; aaj sirf jo due ya done. Home: Mon→ab, 4 part lines. Coach: pichhle 7 poore din, same rule. Habits: water sheet (Food jaisi), steps/sleep type, tick + supplements par Yes/No. Food card: Ate it Food page par us meal tak le jaata hai; naya Up next; Log food hata. Workout card par pehle 3 exercises aur progress.
- **Kyun:** Probid, WORK-TRACKER C14–C18 (option 1 chuna, 3 Nov).
- **Updated:** backend apps/clients/metrics.py, apps/activity/dashboard.py, tests/test_plan_adherence.py, tests/test_client_home.py; app home_screen/home_model/home_parts/home_sheets, food_screen (meal param), router, overlays (confirmAction cancel label), food_log_screen (Now); docs/WORK-TRACKER.md

### 2026-11-03 · Log food — Other time with hour : minute boxes; sheets own their text boxes
- **Pehle:** Other time sheet me time − / + stepper se (15 min) badalta tha. Create custom food sheet apne text box `.whenComplete` me dispose karti thi, isliye Save/Cancel ke baad laal error. Upar ki added-food list me rows alag height ki, kcal line ke beech me. Back-press confirm ke buttons bade.
- **Ab:** Other time: ghanta (1–12) : minute (00–59) ke 2 box aur AM/PM switch, Now / 30 min ago chips; aage ka time nahi chalta. `showAppSheet(owns: [...])`: sheet ke controllers sheet ka route hatne ke baad hi dispose hote hain. Added list: same height rows, kcal right side, chhota remove, group heading me ginti + kcal. Back-press confirm ke buttons small. Preview this meal me kcal right side ek seedh me.
- **Kyun:** Probid, WORK-TRACKER section B (11, 12, 13) aur 3 Nov screenshot.
- **Updated:** app/lib/core/widgets/overlays.dart, food/food_log_screen.dart, food/food_parts.dart, food/food_screen.dart, app/test/food_sheets_test.dart, docs/WORK-TRACKER.md

### 2026-11-03 · Food page polish (phone feedback)
- **Pehle:** Log water button poori width; meal photo kholne par baaki photos tak nahi ja sakte the; calories sheet ek lambi list; week card ki din wali line wrap ho jaati thi; sheet khuli ho to toast sheet ke title par aa jaata tha (sheet tab bar ke upar thi, toast height se naapta tha); kal ke meal par sirf "Log this meal for yesterday".
- **Ab:** Water button normal size. Photo viewer meal ki saari photos me next/prev. Calories sheet 2-column tiles. Week card din ki line ek line me, "This week" bold. Toast sheet ka screen par asli top naapta hai. Kal ke missed meal par aaj jaise saare options; Log food `?date=` se kal me add karta hai.
- **Aur:** Off-plan food add karte hi Eaten (pending hata, migration `0011_foodlog_no_pending`). Water sirf aaj aur kal log hota hai.
- **Kyun:** Probid 2026-11-03 phone screenshot.
- **Updated:** core/widgets/overlays.dart, app/router.dart, client/food/food_screen.dart, food_sheets.dart, food_log_screen.dart, food_model.dart, docs/WORK-TRACKER.md

### 2026-11-03 · Train page food (section A1–A10)
- **Pehle:** Bottom sheet khulne par tab bar dikhta tha. Calories sheet me Left 1958 aur Still ahead 1960 (har food alag round). Edit portions me decimal blur par hi save hota tha. Log food se plan wale meal me add kiya food turant "Eaten" aur gina jaata tha, "Ate it" sirf toast dikhata tha. Skip bina pooche ho jaata tha. Logged meal ke foods tap hote the, preview nahi tha. Water card me −/+ buttons, har din aaj ka water dikhta tha, target client ke plan se. Week strip sirf ek hafta, Monday ko kal (Sunday) nahi dikhta tha.
- **Ab:** Koi bhi sheet khuli ho to tab bar chhupta hai. Calories sheet ek baar round karti hai (`kcal_exact`) aur har line ka matlab likha hai, Got it hata. Stepper type karte hi save. Food / meal skip par confirm. Mark as eaten ka confirm groups (Will be logged / Already logged / Added outside the plan) aur photos dikhata hai. Today's calories card me Plan / Off-plan / Skipped rangeen bar. Aaj ke unlogged planned meal me Log food se add kiya food `pending` rehta hai (gina nahi jaata) jab tak "Ate it" (confirm ke saath) ya meal ka Mark as eaten na ho; gina hua food "Not logged yet" se wapas. Other time aur pichle din ka food turant gina jaata hai. Logged meal: foods tap nahi hote, "Preview this meal" (foods, totals, photos, Edit portion → Edit & Log). Logged meal ki photos foods ke neeche, photo delete par confirm. Water card: water habit nahi to "Water habit is not assigned to you yet"; ek "Log water" button sheet kholta hai (− / ml / +, value type kar sakte hain); 3-dot → History (is hafta + pichhle 3); target coach ka (habit target, warna plan); us din ka water. Week strip me pichhla hafta bhi (swipe), Monday ko last Sat-Sun dikhte hain; kal ka chhoota meal "Log this meal for yesterday". This week card Monday ko last Sat-Sun bhi dikhata hai, average sirf is hafte ka, chune din par meals logged.
- **Kyun:** Probid WORK-TRACKER section A (2026-11-03).
- **Updated:** app/lib/app/shell/app_shell.dart, client/food/food_model.dart, food_parts.dart, food_screen.dart, food_sheets.dart; backend/apps/nutrition/models.py (+ migration 0010_foodlog_pending), serializers.py, services.py, views.py; tests/test_client_food.py, test_offline_sync.py; docs/architecture/api-endpoints.md, docs/WORK-TRACKER.md

### 2026-11-03 · Food list card, scrollbars, swap sheet amount
- **Pehle:** Log food ki list ka scrollbar card ke andar rows aur + buttons ke upar chalta tha; header sirf chhoti grey line. Past check-ins me scrollbar Missed/Replied aur arrow ke upar. Swap sheet me Oats "8 tbsp" (meal me "1 cup").
- **Ab:** Ek theme-wide patla scrollbar (4 px, gol, track nahi); scroll wali card lists right me 12 ka gutter rakhti hain. Food list card: upar band me title + count, rows 58 high, line sirf rows ke beech. Swap sheet aur Swapped toast server ka amount dikhate hain, planned me coach ki unit (`planned.amount`).
- **Kyun:** Probid 2026-11-03 screenshots.
- **Updated:** app/lib/core/theme/theme.dart, client/food/food_log_screen.dart, food_sheets.dart, client/checkins/checkins_screen.dart, backend/apps/nutrition/views.py, tests/test_meal_item_swaps.py

### 2026-11-02 · Check-ins — builder settings for number, choice, measurements, photos
- **Pehle:** Number hamesha stepper (0.1), quick pick sirf weight par; choice hamesha bade boxes; measurements sab optional aur cm me; photo slot naam builder se nahi badalte the.
- **Ab:** Question me `settings`. Number: Stepper ya Field, Min/Max/Step, Quick pick on/off + step (client ke pichhle jawab ke aas-paas 5 chips; weight me last weigh-in). Single/multiple: style coach nahi chunta: question ke hisaab se apne aap (subtitle ya lambe options = bade boxes, 5+ chhote options = chips), option ke saath subtitle ("Option | subtitle"). Measurements: har row cm/in (in wali value cm me save hoti hai) aur Required. Photo: slot naam (max 6). Server min/max aur required rows check karta hai.
- **Kyun:** Probid 2026-10-31 list, R3–R8 (OK 2026-11-02).
- **Updated:** backend/apps/checkins (models, migration 0009, serializers, services, client_page, library, client_forms), tests/test_question_tags.py; app forms_common.dart, checkins_weekly.dart, checkins_daily.dart, checkins_model.dart; docs/WORK-TRACKER.md

### 2026-11-02 · Toast — near the timer bar and just above an open sheet
- **Pehle:** Workout logger me toast mini timer bar se kaafi upar tairta tha (offset me tab bar ka 75 bhi juda tha, jabki logger par tab bar nahi). Koi bottom sheet khulte hi toast screen ke top par chala jata tha.
- **Ab:** Logger me toast bar ki naapi hui height se 10 upar. Sheet khuli ho to toast sheet ke upar wale kinare se 10 upar; sheet itni lambi ho ki jagah na bache tabhi top par.
- **Kyun:** Probid 2026-11-02 screenshots.
- **Updated:** app/lib/core/widgets/overlays.dart, app/lib/features/client/train/workout_screen.dart, train_parts.dart, docs/WORK-TRACKER.md

### 2026-11-02 · Check-ins — admin builds every weekly question (no inbuilt ones)
- **Pehle:** Weekly check-in me "Body measurements" step app/server khud jodta tha; note question ke suggestion chips app me fix the; photo question me "No photos this week" hamesha; number me sirf − / + (type nahi kar sakte); weekly me "Other" option nahi chalta tha.
- **Ab:** Builder me naya answer type **Body measurements** (admin measurements chunta hai; kuch na chune to client ke tracked). Short/long question me **Suggestions** (ek line ek chip, max 8). Photo question me toggle **Show "No photos this week"**. Number stepper ke beech type box (weekly + daily). Weekly me "Other" option + text field ("Other: …" save hota hai). Weight tag wale number question me "This morning / Last week" quick pick apne aap. Single choice hamesha bade boxes. Purane weekly forms me migration ne measures question (photo se pehle) aur note chips daal diye. Weekly me measures question photo wale hafte hi aata hai, aur period ki entry ho chuki ho to nahi.
- **Kyun:** Probid 2026-10-31: "sare questions admin banaega".
- **Updated:** backend/apps/checkins/models.py, migrations/0008, serializers.py, services.py, client_page.py, defaults.py, library.py, client_forms.py, tests; app/lib/features/admin/forms/forms_common.dart, client/checkins/checkins_parts.dart, checkins_weekly.dart, checkins_daily.dart, checkins_model.dart; docs/architecture/data-model.md

### 2026-11-02 · Food — meal: add several photos first, then Mark as eaten
- **Pehle:** Log se pehle sirf ek photo (Change se replace hoti thi); baaki photos log ke baad hi add ho sakti thi.
- **Ab:** "Upload photo and mark as eaten" ke baad Add photo se 4 tak photos, har photo par alag remove. Ek Mark as eaten sab photos ke saath meal log karta hai. API: eat op `photos: [..]` (max 4), purana `photo` bhi chalta hai.
- **Kyun:** Probid 2026-10-31.
- **Updated:** backend/apps/nutrition/views.py, tests/test_food_phase3.py, app/lib/features/client/food/food_screen.dart

### 2026-11-02 · Docs — work tracker (Completed / Remaining)
- **Pehle:** Probid ki poori list (Completed, Remaining A–S, decisions) kisi file me nahi thi.
- **Ab:** `docs/WORK-TRACKER.md`: Completed 1–11, Remaining A–S Probid ki numbering me, har item par status mark (✅ 🔧 ◐ ⬜), abhi chalta kaam, code se cross-check, incomplete notes. HANDOFF.md aur CURRENT.md se link.
- **Kyun:** Probid: kitna kaam hua, kitna baki, ek file me.
- **Updated:** docs/WORK-TRACKER.md, docs/HANDOFF.md, docs/phases/CURRENT.md

### 2026-11-02 · Food — foods added outside the plan: one line each, Ate it, Edit portion
- **Pehle:** Meal card me "Also logged · outside the plan" wale foods ka sheet sirf Log more / Delete deta tha; portion badal nahi sakte the; row me time aur reason stack the.
- **Ab:** Har food ek line me, planned foods jaisa (naam, amount, Eaten, kcal). Tap par planned food jaisa sheet: stepper (jo log kiya wahi default, food ka default nahi), "Logged …" line, 4 macro boxes, Save portion, Ate it, Log more, Not eaten (Undo ke saath). Naya API `PATCH me/food-log/<id>/ {quantity}`.
- **Kyun:** Probid 2026-10-31.
- **Updated:** backend/apps/nutrition/views.py, tests/test_client_food.py, app/lib/features/client/food/food_screen.dart, food_model.dart, docs/architecture/api-endpoints.md

### 2026-11-02 · Food — swapped food Planned = coach's portion; food list crash
- **Pehle:** Swap ke baad Edit portions me "Planned 1 g" dikhta tha (coach ki 1 slice wali value grams me), aur Set to default food ka apna default deta tha. Food list me unit ke bina wala food (grams) app crash karta tha (Null is not num).
- **Ab:** Swapped food ka Planned = coach ke diye portion ke barabar kcal wala swap amount (jaise 120 g). Edit portions swap ke grams badalta hai; Set to default wapas usi planned grams par. Food list null values safely padhti hai.
- **Kyun:** Probid 2026-10-31 / 11-02.
- **Updated:** backend/apps/nutrition/views.py, services.py, tests/test_food_phase3.py, app/lib/features/client/food/food_log_screen.dart

### 2026-10-31 · Edit home bar, Add card list, check-in edit same day, weekly as a list
- **Pehle:** Edit home me Cancel/Done upar aur neeche dono; Add card ek simple menu; Sent check-in card bada; check-in 6 din tak edit; weekly ek sawal ek page; daily me weight sawal ka naam "Morning weight" fixed.
- **Ab:** Phone pe Edit home me bottom nav chhupta hai, uski jagah "Edit home" bar (Cancel, Done). Add card sheet me har card ka icon, naam aur kya dikhata hai. Sent daily check-in: ek line "Sent ✓ · time", tap = Check-ins page (wahan Edit answers). Daily aur weekly check-in sirf usi din edit (server bhi mana karta hai). Weekly ab ek list me saare sawal, Send; sent ke din "Edit answers" (photos waise hi). Daily ka weight sawal form me jo naam hai wahi dikhata hai.
- **Kyun:** Probid ka feedback.
- **Updated:** app shell (hideBottomBar), home_screen, checkins_weekly, checkins_daily, backend checkins/views.py, tests · Decision D-87/D-88

### 2026-10-31 · Form sawalon pe Progress tag (D-88)
- **Pehle:** Sirf seed ke 7 sawalon pe tag tha; form builder me naya Weight sawal Progress me nahi jaata tha.
- **Ab:** Question editor me "Progress tag": Weight, Height, Body fat, Muscle mass, body sizes, Sleep, aur scale ke liye Energy/Mood/Hunger/Soreness. Kisi bhi form ka tagged jawab weigh-ins / profile / measurements me save hota hai. Naye number sawal me "weight"/"height" likha ho to tag apne aap lagta hai. Row pe "Tag: Weight (kg)".
- **Kyun:** Probid: trainer weight daily, weekly ya kabhi kabhi le sake.
- **Updated:** backend checkins/serializers.py + services.py (height), app admin/forms, tests/test_question_tags.py · Decision D-88

### 2026-10-31 · Home Progress card tabs, adherence % (D-87)
- **Pehle:** Progress card me sirf ek lift (Barbell Bench Press), muscle mass nahi, adherence sirf "2 of 5".
- **Ab:** Tabs Weight · Body fat · Muscle · Strength, sab start se, har tab me likha hai data kahan se aata hai. Strength = sab exercises ka average % (Epley 1RM, pehla din vs latest din) + top 3 lifts. Muscle mass naya measurement; na ho to lean mass (weight − fat). Adherence bada % + "2 of 6 days".
- **Kyun:** Probid: accurate values aur source batao.
- **Updated:** backend activity/dashboard.py, checkins/progress.py + models.py (muscle_mass), app home_screen/home_model, progress_model, tests · Decision D-87

### 2026-10-30 · Phase 6: Home cards aur Train strip (D-87)
- **Pehle:** Home ke cards ka order fix tha; Workout card me puri exercise list; Train strip me workout ke naam; logger me kg / Bodyweight tabs.
- **Ab:** Home pe hi "Edit home": cards drag karo, ✕ se hatao, Add card se wapas lao, Done (DB me save, har device pe same). Naye cards: Daily check-in, Progress summary, Weekly adherence, Rest timer (sirf web). Workout card me ek button Start / Continue. Train strip me sirf din + date. Logger ka Load switch hata.
- **Kyun:** Batch 1 Phase 6, Probid ne plan OK kiya.
- **Updated:** backend activity/dashboard.py, clients home_layout (migration 0008), app home_screen/home_model, train_screen, workout_screen/model, tests · Decision D-87

### 2026-10-30 · Roti "1 piece / 238 kcal" checked (D-86)
- **Pehle:** Phone test me roti "1 piece" ke saath 238 kcal (2 roti) dikhi. Client activity detail me Amount "2 1 piece" aata tha.
- **Ab:** Database sahi hai: 2 × "1 piece" (40 g) = 80 g = 238 kcal. Food page, item sheet aur log sab "2 pieces" dikhate hain. Activity detail ab bhi "2 pieces" likhta hai (`name_label`).
- **Kyun:** Unit ka naam hi "1 piece" hai; jo jagah sirf unit ka naam dikhati thi wahan quantity chhoot jaati thi.
- **Updated:** backend nutrition/swaps.py, clients/account.py, tests/test_unit_labels.py · Decision D-86

### 2026-10-30 · Offline food taps are kept and synced (D-86)
- **Pehle:** Offline me food pe "Ate this" dabaya to row kuch der baad "Not logged yet" ho jaati thi. Wajah: kisi aur sync (pani) ke baad app server ka purana din le aata tha, aur queue se baad me aaya jawab chhod deta tha. Server ne koi queued change mana kiya to chupchaap hat jaata tha.
- **Ab:** Jab tak meal ke changes queue me hain, Food screen apna dikhaya hua din rakhti hai (reload aur app dobara kholne par bhi, cache me). Queue se baad me aaya jawab screen par lagta hai. Mana kiya hua offline change toast me dikhta hai. Log food ki list net aate hi dobara load hoti hai.
- **Kyun:** Probid ke phone test me Curd ka log kho gaya tha.
- **Updated:** app core/offline/outbox.dart, app_shell.dart, food_model.dart, food_log_screen.dart · Decision D-86

### 2026-10-30 · Food, progress photos, app icon — phone test fixes (D-86)
- **Pehle:**
  - Sab food log karne ke baad bhi "404 kcal left" aata tha, kyunki target plan ke stored number se aata tha.
  - Meal ka target editor me tha. Koi bhi meal time se pehle log ho sakta tha.
  - Logged par ek tap se meal un-log ho jaata tha.
  - Add photos me ek baar me ek hi photo, aur kisi bhi din ki photo server se delete ho sakti thi.
  - Launcher icon chhota dikhta tha.
- **Ab:**
  - Target = coach ke assign kiye foods ka total. Meal target hataya.
  - Meal apne time se 30 min pehle khulta hai. Usse pehle "Opens at 1:00 pm" dikhta hai, aur server bhi mana karta hai.
  - Did you eat this? (photo ke saath), logged food badalne par confirm, Un-log confirm.
  - Edit portions me Planned + Edited + Set to default. Eaten/skipped naam halke.
  - Phone portrait only. Toast bottom bar ke theek upar.
  - Add photos me Front/Side/Back tabs, ek Save. Apni photo sirf usi din change/delete.
  - Icon blue background par bada TWV.
- **Kyun:** Probid ka phone test (30 Oct).
- **Updated:** backend nutrition services/views, checkins views, activity dashboard, settings, reminders, tests · app food, home, progress, main, app_shell, trainer meal editor, meal builder, Android icons · Decision D-86

### 2026-10-29 · Phase 5 — 3-dot menus, status bar, animations (D-85)
- **Pehle:**
  - Meal aur Workout options ☰ icon se khulte the.
  - Home se nikalne ke baad status bar ke icons safed reh jaate the aur safed page par dikhte nahi the. Wajah: sirf Home/Dashboard style set karte the.
  - Page badalna, button press, menu aur list sab bina animation ke the.
- **Ab:**
  - Menus ke liye ⋯ icon hai. More tab ☰ hi rehta hai, kyunki wo page kholta hai.
  - Har page par status bar ke icons kaale hote hain. Sirf blue hero wale pages par safed.
  - Page aur tab change fade ke saath hota hai (250 ms).
  - Har tap par halka press effect hota hai.
  - Field focus par border aur label animate hote hain.
  - Menus, sheets aur dialogs smooth khulte hain.
  - Food log aur workout sets me row add/remove animate hota hai.
  - Phone me "Remove animations" on ho to koi animation nahi chalta.
- **Kyun:** Probid ka batch 1, Phase 5.
- **Updated:**
  - app/lib/core/theme/motion.dart (naya), theme.dart
  - app/lib/core/widgets/hover.dart, overlays.dart, input.dart, client.dart, animated_rows.dart (naya)
  - app/lib/app/router.dart, shell/app_shell.dart
  - app/lib/features/client/food/food_screen.dart, train/workout_screen.dart
  - test/motion_test.dart
  - docs/screenshots/batch1/phase5
  - Decision D-85

### 2026-10-29 · Phase 4 — phone ka back button app band nahi karta (D-84)
- **Pehle:**
  - Train, Food, Progress ya kisi bhi page par Android back dabane se app band ho jaata tha.
  - Wajah: har page `go` se khulta hai, router me ek hi page rehta tha, aur back sunne wala koi nahi tha.
  - Client ki bottom bar har page par dikhti thi, logger par bhi.
- **Ab:**
  - Sub-page par back dabane se uska section khulta hai (Food log → Food, logger → Train).
  - Tab par back dabane se Home khulta hai.
  - More se khule page par back dabane se pehle More, phir Home khulta hai.
  - Home par back dabane se "Do you want to exit the app?" sheet aati hai (Exit / Cancel). Workout chal raha ho to "Your workout is still in progress" aur Resume workout bhi dikhta hai.
  - Check-in forms back par draft save karte hain, aur logger me back pehle rest panel band karta hai.
  - Client bottom bar ab sirf Home, Train, Food, Progress aur More par dikhti hai.
- **Kyun:** Probid ka batch 1, Phase 4.
- **Updated:**
  - app/lib/app/shell/back_nav.dart (naya), app_shell.dart
  - app/lib/features/client/train/workout_model.dart, workout_screen.dart
  - app/lib/features/client/checkins/checkins_weekly.dart, checkins_form.dart, checkins_daily.dart
  - test/back_nav_test.dart, test/back_shell_test.dart
  - docs/screenshots/batch1/phase4
  - Decision D-84

### 2026-10-29 · Phase 3 — har food ka apna state, khaya vs plan, 4 photos tak (D-83)
- **Pehle:**
  - Poora meal hi Logged ya Skipped hota tha. Ek food khaya, ek chhoda, ye nahi bata sakte the.
  - Meal line par sirf plan ke kcal dikhte the, khaya kitna ye nahi.
  - Ek meal me ek hi photo lagti thi.
  - "Eaten after all" aur Home ka "Ate it" bina puche log kar dete the.
  - Delete entry turant ho jaata tha.
  - Trainer ke meal plan editor me "Daily target" chips the.
- **Ab:**
  - Food par tap karne se ye options aate hain: Ate this / Skip this food / Not logged yet / Set to default (jab portion badla ho) / Had something else.
  - Har food par Eaten / Skipped chip dikhta hai, aur portion badla ho to "Edited" tag.
  - Meal line ab "Logged 12:08 pm · ate 847 of 847 kcal · 52 g P" jaisi dikhti hai. Aadha khaya meal "Partly eaten · Ate 238 of 620 kcal so far" dikhata hai.
  - Skipped meal sirf client ke tap se badalta hai: button ab "I ate it" hai (pehle "Eaten after all"), aur "Did you eat this?" confirm aata hai. Home "Ate it" par bhi yahi confirm hai.
  - Delete entry par "Delete this entry?" confirm aata hai, aur wo food wapas "not logged yet" ho jaata hai.
  - Ek meal me 4 photos tak lag sakti hain: pehli photo ke saath "+N", "Add another photo" aur "Remove photos".
  - kcal aur macros match na karein to server log me warning jaati hai.
  - Trainer meal log par "Partly eaten · X of Y kcal" aur "+N" photos dikhte hain. Meal plan editor se daily target hata diya gaya.
- **Kyun:** Probid ka batch 1, Phase 3 (3.3 b, 3.4 haan, 3.6 haan "3-4 minimum"). Client ko accurate dikhna chahiye ki usne kitna khaya aur kitna assign hua tha.
- **Updated:**
  - Backend: backend/apps/nutrition/models.py, services.py, views.py, migrations/0009, tests/test_food_phase3.py
  - Client app: app/lib/features/client/food/food_model.dart, food_screen.dart, food_sheets.dart, home/home_screen.dart
  - Trainer app: app/lib/features/trainer/client_profile/cp_logs_detail.dart, cp_plans_meal_edit.dart
  - Docs: docs/architecture/data-model.md, api-endpoints.md, docs/screenshots/batch1/phase3
  - Decision D-83

### 2026-10-29 · Phase 2 — photos in form answers; logout; .env and server commands in README
- **Pehle:** Admin → client → Forms: onboarding ke start photos tabhi dikhte jab saare 9 parts bhar chuke hon, warna photo ki jagah sirf "Photo" likha aata. Bheje hue forms ke photo answers bhi sirf "Photo" text the (server sirf ye shabd bhejta tha). Logout web par push band karne mein atak sakta tha, aur do baar chalne par session do baar saaf hota.
- **Ab:** Start photos bhejte hi thumbnails dikhte hain (8 of 9 parts par bhi). Form answers ke photos `photos` list mein aate hain aur thumbnails bante hain, admin mein bhi aur client ke bhare hue form mein bhi (pehle "Sent" likha aata tha). Onboarding form (automation ya "Send a form") ab alag copy nahi banata: client ko "Finish your setup" notification jaata hai jo setup kholta hai, list mein ek hi "Onboarding questionnaire". Logout ek hi baar chalta hai, server calls 3–5 s mein ruk jaati hain, web push ka deleteToken intezaar nahi karwata. `SERVE_MEDIA=True` `backend/.env.example` mein. README: `.env` banana (har line ka matlab) aur live server ke commands kahan aur kaise chalane hain.
- **Kyun:** Probid ka batch 1, Phase 2 (onboarding photos nahi dikh rahe the) aur logout error.
- **Updated:** backend/apps/checkins/client_forms.py, services.py, client_page.py, views.py, app/lib/features/client/checkins/checkins_form.dart, app/lib/features/trainer/client_profile/cp_forms.dart, app/lib/app/services.dart, app/lib/core/push/push.dart, backend/.env.example, README.md, deploy/README.md, tests/test_onboarding.py, tests/test_client_checkins.py, docs/screenshots/batch1/phase2

### 2026-10-29 · Phase 1 — one calculation module for every number (D-82)
- **Pehle:** Har khaana save karte waqt round hota tha (kcal poora number), phir total judta tha, isliye 10 chhoti cheezon me total 4-5 kcal kam aata. Admin food diary me day total kat jaata tha (1799.6 → 1799). Volume ke teen alag formule the. Records me sirf sabse bhaari set.
- **Ab:** `backend/apps/common/calc.py` me saare formule (volume, duration, rest, records + Epley 1RM, nutrition total, 4/4/9 kcal check), har formula comment me. Food log bina round kiye save (3 decimal), sirf dikhate waqt round. Client app aur admin ka number same (Vikram: 1701 = 1701, 4778 kg = 4778 kg).
- **Kyun:** Probid ka batch 1, Phase 1: "numbers accurate chahiye".
- **Updated:** backend/apps/common/calc.py, nutrition/models.py + migration 0008, nutrition/services.py, serializers.py, views.py, training/services.py, models.py, serializers.py, views.py, clients/logs.py, account.py, checkins/progress.py, tests/test_calc.py, docs/architecture/data-model.md, docs/screenshots/batch1/phase1 · Decision D-82
- **Phone app (part 2):** Food page ring, macros aur meal card ab server ka total dikhate hain (unrounded se bana), phone par khaana log/undo karne par sirf badla hua hissa upar se jodta hai. Pehle phone khud rounded rows jodta tha (3 × 41 = 123, server 122). Workout volume ka ek hi rule (`setVolume`, server ke `calc.set_volume` jaisa). Tests: app/test/food_totals_test.dart (4 pass).

### 2026-10-29 · Tests — coach missed-workout test no longer fails on some days
- **Pehle:** `test_missed_workout_and_plan_end` kehta tha "admin ko koi missed-workout notice nahi". Par admin khud kuch demo clients ka trainer hai (D-57), to jis din unka workout miss hota, admin ko sahi notice milta aur test fail ho jaata (Deploy develop ruk gaya).
- **Ab:** test sirf Riya (Aman ki client) ke liye check karta hai ki admin ko notice nahi gaya. App ka code nahi badla.
- **Updated:** backend/tests/test_coach_notices.py

### 2026-10-29 · Plan save with a new exercise; exercise picker search (D-81)
- **Pehle:** Client ke plan me naya exercise add karke Save karne par "Could not save the plan" aata tha (naye exercise ki id null jaati thi, server mana karta tha). Add exercise drawer ek baar me 200 exercises maangta tha (server 100 hi deta tha, baaki kabhi nahi dikhte) aur search sirf browser me hota tha.
- **Ab:** Null id = naya exercise, plan save hota hai, purane rows ki id wahi rehti hai. Drawer 50-50 karke laata hai (scroll par aur), search server par typing rukne ke 400 ms baad, muscle tabs bhi server par.
- **Kyun:** Probid (29 Oct) ka screenshot + "ek ek caracter pe search na ho".
- **Updated:** backend/apps/training/serializers.py, tests/test_plan_save_d81.py, app/lib/features/trainer/client_profile/cp_plans_edit.dart · Decision D-81

### 2026-10-28 · Push icon = TWV logo; README daily commands (D-80)
- **Pehle:** Notification me safed ghanti (ya grey square) dikhti thi. README me roz ke local commands ek jagah nahi the.
- **Ab:** Status bar me TWV logo (safed), notification me logo blue. README me "Daily local commands": pull, API / Celery, app Chrome + phone, push_test, push se pehle checks.
- **Kyun:** Probid: "icon nahi aata", "readme me sare commands likh do". Push moto g54 aur web par chal gaya (asli server key + `requests`).
- **Updated:** app/android/app/src/main/res/drawable-*/ic_stat_notify.png, values/colors.xml, AndroidManifest.xml, README.md, docs/decisions/0080 · Decision D-80

### 2026-10-28 · Push notifications reach the phone (D-80); working set back to develop
- **Pehle:** Phone / browser par push nahi aata tha. App har start par token bhejta tha, server dusri baar 400 deta tha, isliye token pehle login wale account par atak jata. FCM ki kisi bhi INVALID_ARGUMENT galti par token delete ho jata. Server Android channel `default` maangta tha jo app me hai hi nahi. Ek device ki galti par baaki devices ko push nahi jata. Approval ka wait karne wale account aur "Allow notifications" ke baad device save nahi hota tha.
- **Ab:** Token hamesha login wale account ke paas (204). Sirf mara hua token hatta hai. Har device ko try. Push har login par start, waiting account par bhi, aur Allow ke turant baad. FCM project key file se bhi milta hai. `manage.py push_test <email>` se seedha test. Android status bar me safed ghanti. FlutterFire ki file par saaf warning. `requests` package add kiya (iske bina server FCM token le hi nahi sakta tha). Galat server key (google-services.json ki copy) par saaf error.
- **Kyun:** Probid: "mere notification aane chaiye", ek-ek kaam ache se. Pehle `working` ko `develop` (4ccacdd) par wapas kiya (Probid ka kehna); purana working backup bundle me.
- **Updated:** backend/requirements.txt, backend/apps/notifications/serializers.py, providers.py, tasks.py, apps/common/management/commands/push_test.py, tests/test_push_d80.py, app/lib/core/push/push.dart, sw_routes_*.dart, app/lib/app/services.dart, permissions_screen.dart, app/web/firebase-messaging-sw.js, app/tool/firebase_web.dart, AndroidManifest.xml, drawable/ic_stat_notify.xml, deploy/nginx.conf, README.md · Decision D-80

### 2026-10-24 · Trainer invite-link access; access notice says what changed
- **Pehle:** Access save par trainer ko sirf "Your access was updated" jata tha (kya badla, nahi likha). Trainer app me Invite link ka button nahi tha, aur invite link ke liye koi access switch nahi tha.
- **Ab:** Access → Clients me do naye switch: **Invite with his link** (on; off karte hi uske banaye/uske naam ke links band, join page "turned off" dikhata hai) aur **Make new invite links** (on; sirf apne liye). Trainer ke My clients header me `Invite link` (switch on ho to). Trainer link sirf apne naam se banata hai, dusre trainer pe nahi bhej sakta. Notice: "Vimal changed your access" + badle hue switch ("Approve sign-ups: on"); kuch na badle to notice nahi. Trainer ka app notice aate hi apna access dobara padhta hai.
- **Kyun:** Gautam: approve wala on kiya to Aman ko pata nahi chala; trainer apne link se invite kar sake ya nahi, aur naya link sirf apne liye bana sake.
- **Updated:** backend/apps/trainers/permissions_catalog.py, trainers/views.py, clients/models.py, clients/views.py, clients/serializers.py, tests/test_invite_access.py, app invite_links_modal.dart, clients_screen.dart, me_tabs.dart, services.dart, docs/screens/behaviour.md, docs/architecture/api-endpoints.md

### 2026-10-24 · Notifications everywhere, live toast fix, admin My profile, email links
- **Pehle:** Live site par toast / live bell 15 min baad band ho jaate the (socket purane token se reconnect karta tha). Trainer ko personal best, goal weight, chhoda workout, plan khatam hone ki khabar nahi milti thi. Client ko plan update / khatam / habit hatane par kuch nahi aata tha. Admin ko trainer join ya client delete request nahi dikhti thi. Reset password email me `localhost:5173` link. Admin ka apna profile page nahi tha.
- **Ab:** Ye sab notifications (D-60). Socket har reconnect par naya token leta hai. Prod me `FRONTEND_URL` default live site. Admin `/me` (My profile) sidebar, account menu aur More se.
- **Kyun:** Probid (2026-10-24).
- **Updated:** app realtime / api_client / services / router / nav_items / me, admin dashboard + More · backend notifications staff / services / reminders, training, nutrition, habits, checkins, accounts, settings · tests/test_coach_notices.py · Decision D-60

### 2026-10-24 · Check-ins — daily check-in rings the coach's bell
- **Pehle:** Client daily check-in bhejta to trainer ko koi notification nahi jaata tha (sirf ek socket event, jise app use nahi karta). Client Undo kare to bhi kuch hatana nahi padta tha.
- **Ab:** Daily check-in par sirf assigned trainer ke bell me row aati hai ("Riya Sharma sent their daily check-in" + weight / sleep / energy), aur app khula ho to toast. Push / email nahi jaata, admin ko nahi jaata. Ye Me → Notifications → New check-in switch ke hisaab se chalta hai. Client Undo kare to wo row hat jaati hai. Review par client ko notification pehle jaisa sirf tab jaata hai jab reply likha ho ("Coach Aman Verma replied").
- **Kyun:** Probid (2026-10-24): "daily checkin submit karta hai to trainer ke pass notification nahi jata".
- **Updated:** backend/apps/checkins/services.py, views.py, tests/test_client_checkins.py · docs/changes.md

### 2026-10-24 · Deploy — nginx finds a new api container by itself, 502 steps in README
- **Pehle:** nginx (`web`) api ka address sirf start par dhoondhta tha. `.env` badal ke `up -d` chalane par naya api container banta tha aur site 502 deti thi, jab tak `restart web` na karo.
- **Ab:** `deploy/nginx.conf` Docker DNS (`resolver 127.0.0.11 valid=10s`) se api ka address har 10 s me dobara leta hai. `deploy/README.md` me "Site shows 502" steps likhe hain, aur root README me ek line.
- **Kyun:** Probid ko 2026-10-24 ko phir 502 aaya ("ye esa readme.md me likh do").
- **Updated:** deploy/nginx.conf, deploy/README.md, README.md

### 2026-10-24 · Notifications page for admin and trainer
- **Pehle:** Admin / trainer ke paas sirf bell dropdown tha (latest 8). Purane notifications dekhne ki koi jagah nahi thi, aur dropdown se kholne par row read nahi hoti thi.
- **Ab:** `/notifications` page: All / Unread tabs, din ke hisaab se rows, tap se page khulta hai aur read hota hai, ⋯ me Open / Mark as read-unread / Delete (Undo ke saath), Mark all read (Undo), Show more, naya notification live upar aata hai. Bell dropdown me "See all notifications", More me Notifications row. API: `notifications/unread/` ab `total` bhi deta hai, rows me `actor_color`.
- **Kyun:** Probid (2026-10-24): "sare notifications dekhne ka page bhi banana hai".
- **Updated:** app/lib/features/trainer/notifications/notifications_screen.dart, app/router.dart, trainer dashboard_parts.dart, admin + trainer More · backend notifications serializers / services / views, tests/test_notifications_page.py · docs/architecture/api-endpoints.md, screens/behaviour.md, screens/status.md · Decision D-59

### 2026-10-24 · Invite link — twv.prowavetech.in domain
- **Pehle:** Invite link `trainwithvimal.app/join/...` dikhata tha. Woh domain hai hi nahi, isliye link khulta nahi tha.
- **Ab:** Link `FRONTEND_URL` se banta hai (`https://twv.prowavetech.in/join/...`). `INVITE_BASE_URL` sirf tab chahiye jab alag domain ho. App me preview / join page bhi wahi host dikhate hain.
- **Kyun:** Probid (2026-10-24): "ye link hai, sahi karo sab jagah".
- **Updated:** backend/config/settings/base.py, clients/models.py, app auth/account_widgets.dart, join_screen.dart, admin invite_links_modal.dart, docs/architecture/data-model.md, docs/screens/behaviour.md

### 2026-10-24 · Deploy — web restart after a new api container
- **Pehle:** D-58 ke deploy me nginx (`web`) purane api container ka address yaad rakhe raha, isliye health check 502 par fail hua. Code aur migration theek chal gaye the.
- **Ab:** Deploy `up -d --build` ke baad `restart web` bhi karta hai, taaki nginx naye api ko dhoondh le.
- **Kyun:** Deploy run 7 (2026-10-24) fail hua tha. Server par haath se ek baar `restart web` chalana pada.
- **Updated:** .github/workflows/deploy-develop.yml · docs/changes.md

### 2026-10-24 · Notifications — toast, bell count, Settings Log out, demo data on live
- **Pehle:** Naya notification sirf bell panel me dikhta tha, bell par sirf red dot (board jaisa). Admin Settings me Log out nahi tha. Live par `seed_demo` fail hota (createsuperuser wala admin hai, doosra admin nahi ban sakta).
- **Ab:** App khula ho to har naye notification ka toast (Open se uska page). Har bell par unread count (9+ tak). Admin Settings me Log out. `seed_demo` live admin ko hi "Vimal" maan ke demo trainers / clients bana deta hai, admin ka login nahi badalta.
- **Kyun:** Probid (2026-10-24).
- **Updated:** app/lib/app/unread.dart, app.dart, core/widgets/badge.dart, button.dart, admin dashboard, admin settings, trainer dashboard, client home / more · backend seed_demo, tests/test_seed_demo.py · Decision D-58

### 2026-10-24 · Firebase on the PC — file table, FlutterFire clean-up
- **Pehle:** README me Firebase steps the, par kaun si file kahan jaati hai ek jagah nahi tha. `flutterfire configure` chalane par apna `app/firebase.json` ban jaata hai jo D-56 wali key file ko replace karta hai, aur push chupchap band rehta hai.
- **Ab:** README "Push notifications on your PC" me files ki table aur FlutterFire clean-up ke steps.
- **Kyun:** Probid ne pehle PC par terminal se FlutterFire jaise commands chalaye the; ab D-56 wala ek hi tarika.
- **Updated:** README.md · docs/changes.md

### 2026-10-24 · Admin trainer profile — admin hamesha trainer bhi
- **Pehle:** Admin ka TrainerProfile sirf `seed_demo` me Vimal ke liye banta tha. Admin khud ko trainer ke roop me invite link / clients me use nahi kar sakta tha.
- **Ab:** Har admin ka trainer profile (is_owner=True) apne aap banta hai (post_save signal + migration `trainers/0003`). Invite link me admin khud ko ya kisi trainer ko chun sakta hai. Link trainer nahi chuna to admin ke naam se banta hai.
- **Kyun:** Probid ne kaha admin bhi trainer ho sakta hai, jaise demo me Vimal hai. Live admin `createsuperuser` se bana tha, uska profile nahi tha, isliye invite modal me trainer list khali aur Create link band tha.
- **Updated:** backend/apps/trainers (services, signals, apps, migration 0003) · backend/apps/common seed_demo · backend/tests/test_invite_links.py · docs/changes.md · docs/phases/CURRENT.md · docs/memory · Decision D-57

### 2026-10-23 · Push notifications (Firebase) in the app + handoff
- **Pehle:** Server push bhej sakta tha, par app phone / browser ko register hi nahi karta tha, isliye push kabhi nahi aata. Firebase keys kahan daalni hai, tay nahi tha. HANDOFF.md 18 Oct ka tha.
- **Ab:** Login ke baad app permission maangta hai aur device ko `devices/` me save karta hai. Log out par device hat jaata hai. Push tap karne par sahi page khulta hai. Web push service worker se aata hai. Saari app keys ek file `app/firebase.json` me (git me nahi), server key `secrets/` me. Live site ke liye GitHub secret `FIREBASE_JSON`. iPhone baad me (Apple account). HANDOFF.md naye account ke liye poora update hua (live server, deploy, push, parked list, branch rule).
- **Kyun:** Gautam: "mere local me bhi set kar do... notification and all", "ye copy ki hui kaha daalni hai", "handoff update kar dena... dusre account se continue karunga".
- **Updated:** app (pubspec firebase_core + firebase_messaging, lib/core/push/push.dart, lib/app/services.dart, lib/main.dart, web/firebase-messaging-sw.js, tool/firebase_web.dart, firebase.example.json), .gitignore, backend/.env.example, .github/workflows/deploy-develop.yml, README.md, deploy/README.md, docs/HANDOFF.md · Decision D-56

### 2026-10-23 · From address, package hide, icon + splash, deploy
- **Pehle:** Integrations me sirf domain tha, emails hamesha hello@domain se. Automations / Emails me Package trigger, Who → Package, Renewal reminder aur Packages tab the (par client ka package set karne ki jagah hi nahi thi). App icon / splash Flutter default. Server deploy ka koi setup nahi tha.
- **Ab:** Integrations → Email sending me "From address" (jaise coach@domain). Package har jagah hidden (code me comment, wapas la sakte hai). Gautam ke logo se app icon + splash (Android, iOS, web). Ek hi domain twv.prowavetech.in: CloudPanel reverse proxy → Docker nginx → app + API, sab Docker me. develop par push = auto test + deploy (GitHub Actions). App id ab `com.trainwithvimal.app` (Firebase apps jaisa). Server folder `~/twv` (root = `/root/twv`, workflow me likha hai) deploy khud banata hai. Detailed steps (SSH key, GitHub secrets, .env, Firebase file `secrets/` me) deploy/README.md me; app me push ka code Firebase project banne ke baad.
- **Kyun:** Gautam ka 23 Oct message (logos ke saath) aur "api ke liye dusri website banane ki jarurat nahi... docker use karo".
- **Updated:** backend apps/gym (serializers.py, integrations.py, models.py), apps/automations (models.py, views.py, engine.py), apps/notifications (views.py, defaults.py, migration 0006), config (settings/base.py SERVE_MEDIA, urls.py), Dockerfile, .dockerignore, tests; app settings_access.dart, automations_common.dart, automation_builder_screen.dart, emails_common.dart, assets/brand, pubspec.yaml, android / ios / web icons + splash, app id (build.gradle.kts, MainActivity.kt, project.pbxproj, about_screen.dart); docker-compose.prod.yml, deploy/ (nginx.conf, env.example, README.md), .github/workflows/deploy-develop.yml, .gitignore; docs · Decision D-55

### 2026-10-23 · Gautam ka feedback — trainer access, settings, tables, tooltips
- **Pehle:** Trainer ka "What clients see" aur access save karne par "Method PUT not allowed" aata tha. Automations aur Assign clients sirf admin. Settings me ek hi "Website / Instagram" field, Timezone / App language, Apple Health card aur Daily digest card dikhte the. Duplicate bina puche copy bana deta tha. Clients table ke header kat rahe the ("NEXT CHECK-", "ACTIO", "ADHERENC"), status pill 3.8 px bahar. Kuch cut text par tooltip nahi tha. New template modal ke tabs poore stretch, buttons bade. Automations list congested, chips 2.9 px overflow, builder ka teesra column kat raha tha. "Assigned to" lists poori lambi.
- **Ab:** PUT theek. Admin kisi ek trainer ko "Create and edit automations" aur "Assign and reassign clients" de sakta hai (Access → Custom). Settings: Website, Instagram, YouTube, Facebook; Timezone, App language, Apple Health card, Daily digest card abhi hidden (code me comment). Har Duplicate pehle confirm puchta hai. Table columns header jitne chaude, header kabhi nahi kat-ta. Har cut text par tooltip. Template modal: chhote fit tabs, chhote buttons, neeche jagah. Automations list compact (Clients column = running + finished), chips overflow nahi, trigger grid sahi columns. Assigned to / Clients on this plan / Used in lists 5 ke baad card ke andar scroll. Phone par app ka naam ab "Train With Vimal" (pehle "twv").
- **Kyun:** Gautam ke 8 screenshots wala message (23 Oct).
- **Updated:** backend apps/trainers (views.py, permissions_catalog.py), apps/accounts/serializers.py, apps/clients/views.py, apps/automations/views.py, apps/notifications/views.py, apps/gym (models.py, migration 0004, serializers.py, views.py, integrations.py), tests/test_trainer_access_extra.py; app core/widgets (overlays.dart confirmDuplicate, table_head.dart, scroll_after.dart), app shell / router / services, android AndroidManifest + ios Info.plist (app name), admin settings, emails, automations, trainers, clients, library pages; docs · Decision D-54

### 2026-10-22 · Admin Settings (built)
- **Pehle:** `/settings` holding page tha (sirf Log out). Regional defaults (units, week start) ka koi setting nahi tha. Branding sirf API me tha, page nahi. Roles matrix me client column aur kuch trainer cells kuch karte nahi the. Integrations sirf state save karte the: WhatsApp disconnect hone par bhi WhatsApp jaata, email domain ka DNS check nahi hota tha.
- **Ab:** `/settings` chaar tabs. General: Gym profile (Save changes, Last saved), Regional & defaults (Units + Undo, Week starts on, Timezone, App language) jo naye client ko milte hain, "Where these details show" links. Branding: logo upload / remove (512 x 512+), 8 colours + hex, theme, draft → Apply / Reset, client app preview. Roles & access: asli trainer / client counts, matrix me sirf woh trainer cells badalte hain jo app sach me maanta hai; baaki locked (tooltip ke saath). Integrations: WhatsApp off = WhatsApp messages skip; email domain ka SPF / DKIM / DMARC check (har ghante bhi), verify hone par emails hello@domain se; Health data types save; Disconnect confirm + Undo. Client app me brand colour / dark theme abhi nahi lagta (Gautam se pucha).
- **Kyun:** Gautam: "jesa pehle tumne kaha vesa karte hai ok... ab banao..sab ache se" (order ka last page: Settings).
- **Updated:** backend apps/gym (models.py, migration 0003, serializers.py, views.py, integrations.py, signals.py, tasks.py, apps.py), apps/notifications (providers.py, tasks.py), apps/accounts/emails.py, config/settings/base.py, tests/test_settings_page.py, app/lib/features/admin/settings/ (new), app/lib/app/router.dart, app/lib/core (icons, colors), docs · Decision D-53

### 2026-10-22 · Admin Emails & alerts (built)
- **Pehle:** `/emails` holding page tha. Built-in messages ke words board se alag the; Trainer invite Access me tha. Team alerts ke switch kahin use nahi hote the (alert sirf trainer ko, fixed channels). Daily digest setting nahi thi. Invite ka WhatsApp text bheja nahi jata tha, `{{date}}` aaj ki date deta tha.
- **Ab:** `/emails` teen tabs. Client messages: board order list (Team group bhi), channel dots, editor (channel tabs, Send by switch, subject / title + message counters, variable cursor par, Reset to default / Delete template + Undo, Saved / Not saved yet, Save), preview (email, push, WhatsApp, in-app), Where it is used (automations ke steps, app ke messages ka note), New template modal + Undo. Team alerts: checkboxes + Enable all asli channels decide karte hain (owner + client ka trainer), Quiet hours, Daily digest (Off / Daily / Weekly, 8 am email; shuru me Off, Gautam ke decision tak). Sender: naam, reply-to, WhatsApp number + Clients see. Phone par list → editor `‹ Messages`.
- **Kyun:** Gautam: "jesa pehle tumne kaha vesa karte hai ok... ab banao..sab ache se" (order: Forms, Automations, phir Emails & alerts, phir Settings).
- **Updated:** backend apps/notifications (defaults.py, models.py, migration 0004, serializers.py, views.py, staff.py, reminders.py), apps/accounts/emails.py, apps/checkins/services.py, apps/clients (services.py, views.py), apps/training/services.py, apps/nutrition/services.py, config/settings/base.py, seed_demo.py, tests/test_emails_alerts.py, app/lib/features/admin/emails/ (new), app/lib/app/router.dart, app/lib/core/theme (colors, metrics, text), docs · Decision D-52

### 2026-10-22 · Admin Automations and Automation builder (built)
- **Pehle:** `/automations` holding page tha. Backend me automations the par koi page nahi; trigger aur step ki lines board se alag thi ("Every Sunday at 09:00", "Send the message '…'"). Plan ends / Package ending ka time nahi tha. Text box me error aate-jaate typing ka focus chala jaata tha.
- **Ab:** `/automations`: 4 counts, har automation ki row (On / Off switch + toast + Undo, trigger, kis ke liye, step chips + "+N more", Running, Finished, Changed, ⋯ Edit / Duplicate / Delete + Undo), sender note, New automation modal (7 starters + Start blank). `/automations/new` aur `/automations/<id>` builder: naam, 15 triggers (All / Client / Schedule / Activity / Progress), trigger settings + "Starts:" line, Package / Trainer, Stop when the client responds, steps (Wait, Send message + preview, Send form, Assign task; ⋯ Move up / down / Remove + Undo; Add a step menu), In plain words + Not ready list, Last 30 days. Save as draft / Turn on / Save and keep on; tab tak kuch save nahi hota. Demo me board ke 5 automations.
- **Kyun:** Gautam: "jesa pehle tumne kaha vesa karte hai ok... ab banao..sab ache se" (order: Forms, phir Automations, Emails & alerts, Settings).
- **Updated:** backend apps/automations (views.py, starters.py, engine.py), seed_demo.py, tests/test_automations_builder.py, app/lib/features/admin/automations/ (new), app/lib/app/router.dart, app/lib/core/widgets/input.dart, docs · Decision D-51

### 2026-10-22 · Admin Forms & check-ins and Form builder (built)
- **Pehle:** Admin ke `Forms & check-ins` aur form builder holding page the. Builder me har change seedha clients tak jata; "Move back to draft" karne se weekly check-in hi band ho jata (app sirf published form leta hai). Onboarding form me board ke purane 15 sawal the.
- **Ab:** `/forms`: asli forms (New client questionnaire ke 57 naye sawal jo app sign-up par poochta hai, PAR-Q bhi), search, Form type dropdown, All / Archived, kaise bheja jata hai, status, ⋯ (Edit questions, Preview, Duplicate, Archive / Restore, Delete + Undo), Create form modal. `/forms/<id>` builder: Add question (9 type), editor, drag / Move up / down, Duplicate, Delete + Undo, Preview (bhar ke dekh sakte), Form details (naam, type, kaise bheja jata), Answers so far. Published form ka change draft me rehta hai jab tak Publish na karo; clients ko purana version milta rehta hai. Profile field bharne wale onboarding sawal ka sirf text / help / Required badalta hai.
- **Kyun:** Gautam: "jesa pehle tumne kaha vesa karte hai ok... ab banao..sab ache se"; onboarding ke naye sawal hi dikhane hain.
- **Updated:** backend apps/checkins (library.py new, views.py, serializers.py, models.py, migration 0007), tests/test_forms_library.py, app/lib/features/admin/forms/ (new), app/lib/app/router.dart, app_icons.dart, colors.dart, app/lib/features/auth/auth_frame.dart (login stats wrap at 900), docs · Decision D-50

### 2026-10-22 · Client fills forms the coach sends (built)
- **Pehle:** Coach ka bheja form (Monthly feedback, Liability waiver, PAR-Q, apna form) client ke app me kahin nahi dikhta tha aur bharne ka page nahi tha. Notification `/checkins` par le jaati thi. Bhara hua form dobara bheja ja sakta tha, aur Undo ke baad form "bhara hua" hi rehta tha.
- **Ab:** Check-ins par har form ka card (To fill, sawal kitne aur kitna time, chips, draft bar + Continue form; bhara hua 14 din tak green Sent). Form page `/checkins/forms/<id>`: ek page ek sawal, har type, review + Edit, Send to Aman (offline bhi), sent card, Undo (form wapas To fill). Notification seedha form kholti hai. Naya endpoint `me/forms/<id>/`, `me/checkins/` me `forms`. Design example Monthly feedback; PAR-Q onboarding me nahi, Forms ka form hi rahega.
- **Kyun:** Gautam ne design approve kiya ("ab banao.. sab ache se"); PAR-Q par: "forms and checkins wale me add rakho".
- **Updated:** backend apps/checkins (client_page.py, views.py, urls.py, services.py, client_forms.py, defaults.py), tests/test_client_form_page.py, app/lib/features/client/checkins (checkins_form.dart new, checkins_screen.dart, checkins_model.dart, checkins_parts.dart), app/lib/app/router.dart (third route level), design/screens/ClientForm*.dc.html, docs · Decision D-49

### 2026-10-22 · Notification links fixed, admin Check-ins, client form design
- **Pehle:** Kuch notifications app me na bane page kholte the: session reminder `/sessions/<id>`, trainer ka meal plan `/meal-plans/<id>`, coach ka bheja form `/forms/<id>`. Admin dashboard ka "Check-ins to review" holding page kholta tha. Client ke paas coach ka bheja form (jaise PAR-Q) bharne ka koi page nahi tha, aur canvas me iska board bhi nahi tha.
- **Ab:** Session notifications `/train` kholti hain, meal plan `/nutrition/<id>`, form ki notification abhi `/checkins` (form page banne par form par jayegi). Admin ke liye `/checkins` aur `/checkins/<id>` trainer wala Check-ins page kholte hain, sab clients ke saath. Naye boards ClientForm / ClientFormWeb (canvas me Client page, Check-ins row ke right): Check-ins par coach ke form ka card (To fill / Continue form / Sent), ek-ek question wala form (yes/no, ek option, kai options, number, scale, short, long), Check your answers, Send to Aman. Design Gautam ke approval par hai, code abhi nahi bana.
- **Kyun:** Gautam: "iske alava kahi kuch baki hai?" par mile gaps; form page ke liye "artifact banao.. us page pehle".
- **Updated:** backend apps/scheduling/views.py, apps/notifications/reminders.py, apps/nutrition/services.py, apps/checkins/client_forms.py + services.py, app/lib/app/router.dart, trainer/client_profile/cp_plans_assign.dart, design/screens/ClientForm.dc.html + ClientFormWeb.dc.html, docs/screens/status.md, docs/phases/CURRENT.md · Decision D-49 (aage, form page ke saath)

### 2026-10-22 · Admin Trainers, Trainer profile, Calendar and Activity log built
- **Pehle:** Admin ke `/trainers`, `/trainers/<id>`, `/calendar` aur `/activity` par holding page tha. Dashboard stat tiles par tooltip aata tha. Approvals me ek row overflow karti thi aur Review button ka text kat jata tha.
- **Ab:** Trainers page (stats, tabs, search, Filter, table / phone list, row ⋯, Add trainer, Deactivate, Move clients, Assign clients). Trainer profile (My profile tabs ka admin mode + Clients aur Access tabs, ⋯ menu me password reset, Move all clients, Deactivate). Team Calendar (All trainers pick, Busiest trainer, block par trainer ka naam, New session me Client + Trainer, Availability har trainer ki). Activity log (search, Who / Person filter, range, kind chips, day groups, Show more, Export CSV). Backend: `activity/?search=`, `trainers/summary/` me `adherence_change`, trainer GET me `access_presets`, notification routes `?tab=` form me; trainer ke apne routes par list ke filters nahi lagte (Clients tab search pehle 404 deta tha). Dashboard tiles ka tooltip hataya, Approvals overflow aur Review button fix.
- **Kyun:** Gautam (22 Oct): "ab aage trainer, calender and activity logs... banado... unme ache se check kar dena", saath me tooltip / Approvals fixes.
- **Updated:** app/lib/features/admin/trainers/*, admin/activity/activity_screen.dart, trainer/me/*, trainer/calendar/*, admin/approvals, admin/dashboard, core (icons, colours, StatCard hug), app/router.dart, backend apps/trainers, apps/activity, apps/notifications, tests/test_admin_team.py, docs · Decision D-48

### 2026-10-22 · Admin Clients and Approvals built
- **Pehle:** Admin ke `/clients`, `/clients/<id>` aur `/approvals` par holding page tha. Dashboard ke buttons (Approvals, Clients, Add client) kuch kaam ka nahi kholte the. Approvals tab filter detail actions (move back) par bhi lagta tha, isliye move back 404 deta tha.
- **Ab:** Clients page (sab clients, Trainer + Joined column, Trainer filter, Invite link, Add client drawer, row menu me Change trainer / Pause / Delete + Undo). Client profile admin ke liye (Change trainer, Edit details me password set karna ya reset link bhejna). Invite links modal (QR, copy, WhatsApp, email, download QR, naya link, sab links). Approvals page (Waiting + History, search, filter chips, Review drawer, Reject / Ask for info / Move back modals, phone par ek line per person). Naye endpoints: `clients/<id>/trainers/`, `clients/<id>/send-reset/`, `clients/check-phone/`; change-trainer me note, fresh start, old trainer ko notice; `trainer_since` field; `approvals/counts/` me `oldest_hours`. Sidebar Approvals badge app khulte hi.
- **Kyun:** Gautam (22 Oct): "ab aage wala clients and approvals ka kar... sahi se karna".
- **Updated:** backend/apps/clients (models, migration 0007, serializers, views, services, onboarding), backend/tests/test_admin_clients.py, app/lib/features/admin/clients/*, app/lib/features/admin/approvals/*, app/lib/features/trainer/clients/*, app/lib/features/trainer/client_profile/cp_model.dart, cp_overview.dart, cp_screen.dart, app/lib/app/router.dart, app/lib/app/shell/app_shell.dart, core/widgets (button text danger, drawer leading, pager empty text), docs · Decision D-47

### 2026-10-22 · Admin dashboard — no search icon in the header
- **Pehle:** Dashboard header me search icon tha jo "Search clients" modal kholta tha.
- **Ab:** Search icon hata diya. Header me Notifications, Add client aur profile (V) menu.
- **Kyun:** Gautam (22 Oct): "dashboard me se search ka icon hata do header se".
- **Updated:** app/lib/features/admin/dashboard/admin_dashboard_screen.dart, admin_dashboard_model.dart, docs/screens/behaviour.md

### 2026-10-22 · Admin dashboard — no overflow, Needs action scrolls, import activity wording
- **Pehle:** Gautam ki machine par stat cards me "BOTTOM OVERFLOWED BY 4.0 PIXELS" aur Trainer performance table me overflow stripes aate the (fixed 80 px height, fixed 90 px bar). Needs action me 5 rows ke baad `Show all` aur har row pe × Dismiss tha. Food import me sirf update hue foods par activity "imported foods 0 foods" likhti thi.
- **Ab:** Stat cards ki height content ke hisaab se (kam se kam 80), adherence bar jagah kam ho to pehle chhota hota hai, table headings "…" + tooltip. Needs action 5 se zyada rows par card ke andar hi scroll hota hai (scrollbar ke saath), × Dismiss hata diya. Activity: "imported 3 foods from Excel", "updated 2 foods from Excel", ya dono ho to "imported 3 foods · updated 2".
- **Kyun:** Gautam (22 Oct) ke admin dashboard aur activity screenshots.
- **Updated:** app/lib/features/admin/dashboard/admin_dashboard_screen.dart, backend/apps/nutrition/views.py, backend/tests/test_food_import.py, docs/screens/behaviour.md

### 2026-10-22 · Typeable steppers, cut text tooltips, Everyone, link card, Log out on My profile
- **Pehle:** Food drawer me Calories box "367.…" kat jata tha. Default serving / unit weight / Amount sirf − + se badalte the. Import me "100 g" wali row ka default serving 1 g ho jata tha, aur group me na aane wali category (Snacks) ka naam kho jata tha. Text field me sirf beech ke text pe click se focus hota tha. "…" se kate text ka poora text kahin nahi dikhta tha. Link item me badi khali picture thi. Assign to clients me sabko ek saath chunne ka option nahi tha. Trainer ka Log out My profile → Account me chhupa tha.
- **Ab:** Calories box chauda (kabhi nahi katta). Default serving, unit weight aur Portion Amount ke number pe tap karke type kar sakte ho (client ke Log food jaisa). "100 g" row → 100 g default serving; "1 (150 g)" → "1 piece"; "1 cup (150 ml)" → "1 cup". Other group ke saath apna category naam (Food.category). Import me ab koi chupa hua match nahi: sirf library group ka naam (Protein, Carbs, Fats, Veg / Vegetables, Fruits, Dairy, Indian dishes, Beverages) usi group me jaata hai; Grains, Egg, Legumes, Chicken, Cereals jaisi baaki categories Other me apne naam ke saath (list ke Group column aur import preview me "Other · Grains"). Edit targets aur library ke baaki steppers (weeks, sets wagairah) ka number bhi tap karke type hota hai. Text field ke box me kahin bhi click → focus. Har "…" wale text pe hover karo to poora text tooltip me (CutText, ~320 jagah). Link item: chhota link card (site, blue address, tap pe khulta hai). Chaaron Assign to clients lists me upar "Everyone" row (sab chuno / hatao; search ke saath "All shown"). My profile me Edit ke paas Log out.
- **Kyun:** Gautam (22 Oct) ke screenshots: calories cut, rice import, Other category, steppers editable, field focus, ellipsis tooltip, link card, Everyone, Log out.
- **Updated:** app/lib/core/widgets/type_number.dart (new), tooltip.dart (CutText, AppTooltip.when), input.dart, client.dart, food_drawer.dart, nutrition_screen.dart, meal_builder_screen.dart, cp_plans_meal_edit.dart, cp_content_drawers.dart (drEveryone), content_drawers.dart, builder_sheets.dart, hb_common.dart, meal_builder_sheets.dart, trainer/me/me_screen.dart, ~90 files Text → CutText; backend/apps/nutrition (models, serializers, importer, migration 0007_food_category), tests/test_food_import.py; docs/screens/behaviour.md, architecture/data-model.md

### 2026-10-22 · Food import template = Vimal's sheet
- **Pehle:** Download template me sirf 10 columns the (Food, Portion_g, Calories_kcal, Portion, Protein, Carbs, Fat, Fibre, Group, Diet). Vimal ki sheet ka Main_Category (veg / non-veg) aur Source column import nahi hota tha; "100 g" jaisa portion bhi ek unit ban jata tha.
- **Ab:** Template me Vimal ki sheet ke saare 15 columns usi order me (Category … Potassium_mg, Source, Main_Category) aur 4 sample rows. Main_Category diet ki tarah padha jata hai, Source food ka source note banta hai (IFCT / USDA), Legumes / Chicken / Fish groups protein me jaate hain, "Sodium (mg)" jaise headers bhi match hote hain, "100 g" unit nahi banta. Import drawer me "Category, Main_Category, Source" row.
- **Kyun:** Gautam: template me import wale fields kam the; uski sheet me itni details hain.
- **Updated:** backend/apps/nutrition/importer.py, tests/test_food_import.py, app/lib/features/library/nutrition/food_import.dart, docs/screens/behaviour.md

### 2026-10-22 · Client profile missing parts; toolbars wrap, chip rows scroll
- **Pehle:** Client profile me target date, health over time, form-check video, supplement stock history aur body map "Not built" the. Nutrition / Food library ~850 px par overflow stripes aate the; chip rows wrap ho jati thi. Trainer dashboard Today rows me client ka avatar (RS) tha. Content drawer me "Plays in the app" row tap karne par kuch kaam ka nahi hota tha.
- **Ab:** Edit details me Target date; History me target date change aur health lines (Since… / … cleared); stock 0 hone par "ran out of" save hota hai aur Compare me "Ran out of stock" row; client logger ke set menu me "Send a form video" (trainer ko notification, Logs workout detail me Watch); Plans exercise drawer me body map. Chip / badge rows ek line me sideways scroll, upar ka toolbar (search, tabs, dropdown) wrap ho sakta hai, tabs scroll. Today rows se avatar hata. Video file row ka tap hata, label rehta hai. Phone par Import from Excel kholne par layout error aata tha (footer phone par stretch hota hai), ab theek.
- **Kyun:** Gautam (22 Oct): client profile ke baaki hisse, form video workout logger me, responsive bina overflow, RS hatao.
- **Updated:** backend/apps/clients (models, serializers, history.py, logs.py, migration 0006), backend/apps/habits/views.py, backend/apps/training (FormVideo, migration 0007, form-video action), tests, app/lib/features/trainer/client_profile/*, clients_parts.dart, client/train/*, core/widgets/media.dart (playVideoFull), library/lib_common.dart (SearchTabsRow, ChipScroll), nutrition, content, meal builder, admin dashboard, trainer dashboard, docs/architecture · Decision D-46

### 2026-10-22 · Habits & supplements rights and look; Content media inside the app
- **Pehle:** Habit ya supplement plan banane / badalne ke liye "Edit gym templates" chahiye tha (default off), isliye Aman kuch add nahi kar sakta tha, sirf dekh sakta tha. Type cards simple the, Frequency tabs poori width me, list rows lambe. Content drawer me video, picture aur PDF naye browser tab me khulte the.
- **Ab:** Trainer apne habits aur supplement plans bana sakta hai aur sirf apne wale badal / delete kar sakta hai; gym wale par "Duplicate it from ⋯ to make your own". Type cards chhote aur simple (42 px: radio · icon · naam · grey hint), Frequency tabs label jitne chaude, list rows chhote. Content: video wahi chalta hai (full screen button player me), YouTube wahi, picture aur PDF app ke andar full screen. Picture cards par apni photo dikhati hai. PDF drawer me pehla page preview ("Tap to read"). Exercise detail me "Client logs" badge right me. Storage ab asli limit hai (20 GB poore hone par upload ruk jata hai). Naya video pick karte hi upload hota hai aur Save se pehle cover frame chun sakte hain (`content/stage/`). New content drawer: tabs fit width, Category select chhota, drop area hover / drag par react karta hai, file aane ke baad drop se replace nahi hota (sirf Replace se), × se nayi file hatao.
- **Kyun:** Gautam (22 Oct): Aman ko permission, type / tick chhote aur simple, tabs fit width, PDF preview, Client logs badge right, storage limit, cover save se pehle, drop area, list height kam, image / video / PDF usi screen me.
- **Updated:** backend/apps/habits/views.py, serializers.py, tests/test_habits_library.py, app/lib/features/library/habits/*, app/lib/features/library/content/*, app/lib/core/widgets/media.dart (showPdfViewer, PdfFirstPage), app/lib/features/library/exercises/detail_screen.dart, app/lib/core/api/api_client.dart (upload), backend/apps/content/views.py (stage, storage limit), backend/apps/training/frames.py (probe_source), tests/test_content_library.py · Decision D-45

### 2026-10-22 · Admin Dashboard and admin More page
- **Pehle:** Admin login karke har page par "This page is on the way" aata tha (admin ka router map khali tha). Dashboard API ke Needs action rows me sub line nahi thi, titles "1 programs" jaise the, aur Trainer performance ka "This week" select kuch nahi badalta tha.
- **Ab:** `/dashboard` board AdminDashboard / AdminDashboardMobile jaisa: 4 stats, 6 at-a-glance tiles (phone par ek list card), Needs action (kind chips, CTA, × dismiss, Show all), Trainer performance (table; phone par rows; This week / This month), At-risk clients (Remind + Undo, Remind all modal skip-24h ke saath), Recent activity (View all). Header: client search modal, bell (notifications), Add client, account menu (Settings, Log out). Phone More page (AdminMoreMobile). Library pages (Programs, Exercises, Nutrition, Habits, Content) admin ke liye bhi khulte hain. API: `dashboard/admin/` me `subline`, `notices`, `unread`, `onboarding_pending.forms_missing`, har Needs action row me `sub`, `?period=month`.
- **Kyun:** Gautam: trainer side poora, ab admin 1-2 screens ache se.
- **Updated:** app/lib/features/admin/, app/lib/app/router.dart, app/lib/features/trainer/dashboard (bell dropdown shared), backend/apps/activity/dashboard.py, backend/tests/test_admin_dashboard.py, docs/screens/status.md, docs/architecture/api-endpoints.md, docs/phases/CURRENT.md

### 2026-10-21 · Content library page
- **Pehle:** `/content` "This page is on the way" dikhata tha; exercise ke "Upload to library" se khali page khulta tha. Content API me card ke liye length, used in, who has it aur storage nahi tha; `content/<id>/detail/` crash karta tha (action ka naam `detail` DRF ke `self.detail` se takrata tha).
- **Ab:** Content library board ke jaisa: categories rail + storage, search, kind tabs, cards 8 per page, item drawer, New / Edit content (upload / YouTube / cover frame / article), Assign to clients (Everyone sirf Vimal), New category, Delete + Undo. Phone par chips aur 2 column. API: `content/summary/`, rows me `length_label`, `uses`, `who`, `file_name`, `frame`; upload par length / resolution / pages bharte hain. Demo items categories me file hue.
- **Kyun:** Gautam: habits ke baad content library, phir admin.
- **Updated:** app/lib/features/library/content/, app/lib/app/router.dart, backend/apps/content/, backend/tests/test_content_library.py, docs/screens/status.md, docs/architecture/*

### 2026-10-21 · Habits & supplements page; Pre-workout supplement timing
- **Pehle:** Trainer ke Library me "Habits & supplements" par "This page is on the way" aata tha. Supplement timing me Pre-workout nahi tha (board me hai).
- **Ab:** `/habits` page board jaisa: Habits (list, editor, Save / Discard, client preview, Assigned to, Assign, Duplicate / Delete + Undo, New habit) aur Supplements (plans, dose and timing modal, quick add, Custom, note, Client sees, Rename / Duplicate / Delete + Undo, New plan). Phone par list → sheet. Unsaved changes ke saath page chhodne ya doosra habit kholne par pehle poochta hai. Daily target max 100,000. Nayi timing `pre_workout` (client app me "before training"). `habits/counts/` batata hai page par kya kar sakte hain.
- **Kyun:** Gautam: trainer ke Library pages poore karo (2026-10-21).
- **Updated:** app/lib/features/library/habits/*, app/lib/app/router.dart (onExit on section pages), core/widgets/tabs.dart (byLabel), backend/apps/habits (Timing, counts, target limit, migration 0004), notifications/reminders.py, tests/test_habits_library.py, docs/screens/status.md, docs/architecture/*

### 2026-10-22 · Meal builder: alternatives in a drawer, smaller amount stepper
- **Pehle:** Portion panel me "Add alternative" ek chhota popover kholta tha; Amount ka − n + poori width me bahut lamba tha.
- **Ab:** "Pick an alternative" drawer khulta hai (Same group / All foods, match %), phone par sheet. Amount stepper 132 wide, unit picker baaki jagah. Client profile ke meal editor me bhi same stepper.
- **Kyun:** Gautam ka feedback (2026-10-22).
- **Updated:** app/lib/features/library/nutrition/meal_builder_screen.dart, client_profile/cp_plans_meal_edit.dart

### 2026-10-21 · Debug-mode errors, value limits, meal plan menu, More page
- **Pehle:** Food library tab tablet width par khali (Diet dropdown bina width ke Row me, debug me layout error). Meal builder me food click karne par "setState called after dispose" (text field focus listener), Assign modal build ke beech list set karta tha, aur portion drawer ka Done button desktop drawer me error deta tha. Edit exercise: cover frames chhoti width par overflow, "Shows on the How to tab" card ke beech me, tablet par fields poori width me lambe. Food drawer me calories / grams me koi limit nahi thi (1.99e+44 kcal tak dikhta tha). Meal plan ke stat cards me Fibre · Water do column le leta tha, aur ⋯ menu me kam options. Phone par page title upar chipka hua. Trainer More page saada tha. Raat 12 baje (IST) se pehle 5:30 ghante tak assign + Undo history chhod deta tha (UTC date se compare hota tha).
- **Ab:** Same-day Undo ab gym ke time (IST) se check hota hai, program aur meal plan dono me. Diet dropdown ki width fixed; text field apna focus listener hata deta hai; Assign list aane par set hoti hai; Done button sirf phone par full width. Frames sideways scroll, card note title ke neeche, ek column me form 680 wide (left aligned). Food values: kcal / g max 9999.9, mg max 99999 typing me hi; save par per 100 g 900 kcal / 100 g / 50,000 mg se upar "Too high". Stat grid 3 + 3 (Fat · Fibre · Water). ⋯ menu: Rename, Edit targets, Add meal, Assign, Clients on this plan, Duplicate, Discard, Delete. Phone par page ke upar 16 px jagah. More page: har row ke neeche ek line, "You" group (My profile, Calendar), neeche app ka naam.
- **Kyun:** Gautam ka test (debug console log aur screenshots, 2026-10-21).
- **Updated:** app/lib/core/widgets/input.dart, select.dart, app/shell/page.dart, features/library/nutrition/* , exercises/edit_screen.dart, trainer/more/more_screen.dart, client_profile/cp_plans_meal_edit.dart, backend/apps/training/services.py, apps/nutrition/services.py

### 2026-10-21 · Exercise library, Exercise page and program day cards fixes
- **Pehle:** Exercise card par "2 progra…" kat jaata tha (⋯ neeche ki line me), video wali exercise par bhi sirf dumbbell icon. Add to program same din me same exercise dobara daal deta tha. Filter kholte hi doosra menu khul jaata tha. Edit page: Equipment dropdown "Ba…" kat ke dikhta tha; step / cue likhte hi naya khali field aa jaata tha aur Add step / Add cue kuch nahi karte the; Pick a video me thumbnail nahi the, "Upload to library" par page badalta tha par modal khula rehta tha; edit ke baad library cards purane rehte the. Exercise page: "Time pe…" kat jaata tha; YouTube do baar likha tha (upar aur player ke neeche exercise name ke saath), aur link ki ek alag line thi. Program builder ke day cards alag-alag size ke the aur exercise list dikhate the.
- **Ab:** Card par ⋯ cover ke kone me, neeche level aur "3 programs" poora. Video ka cover na ho to video ka pehla frame (ffmpeg, ek baar bana ke save) card, Exercise page aur Pick a video me. Add to program me jis din exercise pehle se hai vo "Added" (tick, chun nahi sakte), program ke neeche "Already on Mon, Fri"; server bhi double nahi daalta. Filter me option list sirf hover / click par. Dropdown menu kam se kam 180 wide, Equipment chhoti width par Level ke upar. Typing se naya field nahi banta; Add step / Add cue naya field jodta hai. Upload to library modal band karke Content library kholta hai. Edit / Exercise page se lautne par cards reload. Stats card: Client logs header me pill, Sets · Time · Rest · RPE · Tempo ek row (phone par 3 + 2). Video card: header me "YouTube link · Open in YouTube", player ke neeche wali line aur link wali line hati. Builder day cards sab ek size: naam, "4 exercises · 35 min", neeche dumbbell (rest me moon).
- **Kyun:** Gautam ka test feedback (screenshots, 2026-10-21).
- **Updated:** backend/apps/training (frames.py, serializers.py, services.py, views.py), apps/content (views.py, library.py), tests/test_exercises.py, app/lib/features/library/exercises/*, lib_common.dart, programs/builder_screen.dart, core/widgets/select.dart, client_profile/cp_plans_parts.dart, docs/architecture/api-endpoints.md

### 2026-10-21 · Nutrition & foods page and Meal plan builder built
- **Pehle:** Library → Nutrition "This page is on the way" dikhata tha. Meal plan sirf client page ke andar edit ho sakta tha; food library, Excel import aur master meal plan builder nahi the. Built-in food delete ho sakta tha.
- **Ab:** Nutrition page: Meal plans tab (cards, ⋯ menu, New meal plan) aur Food library tab (table / phone rows, filters, pager, Create / Edit food drawer, Excel import). Meal plan builder `/nutrition/:id`: targets, meals → options → foods, Portion and swaps panel (desktop side column, phone / tablet drawer), alternatives, client permissions, Assign (sirf apne clients, "Moves here" badge), clients drawer. Publish = save + clients ko bhejna; draft banner (Discard / Publish now), bahar jaane par "Publish your changes?" (Publish / Don't publish / Cancel). Built-in food read-only; team food delete ho sakta hai.
- **Kyun:** Plan ka next step (Nutrition & foods), boards Nutrition, NutritionMobile, MealPlanBuilder, MealPlanBuilderMobile.
- **Updated:** backend/apps/nutrition (views, serializers), tests/test_meal_plans.py, app/lib/features/library/nutrition/*, app/lib/app/router.dart, app/lib/core/theme/colors.dart, cp_plans_meal_edit.dart, docs/architecture/*, docs/screens/status.md · Decision D-44

### 2026-10-21 · Programs list refresh, card layout, exercise drawer in the builder
- **Pehle:** Builder band karke Programs par aate the to naya program ya naya naam card me nahi dikhta tha (list reload builder ke band hote waqt chalta tha aur fail ho jata tha). Desktop card me icon upar, name aur level neeche; "By you / Gym" badge baaki tags ke saath left me. Builder me "Exercise details" seedha exercise page khol deta tha.
- **Ab:** Builder band hone ke baad list reload hoti hai, card turant naye naam, week aur "Edited" ke saath. Card me name aur level icon ke right side (phone aur desktop dono), owner badge tags wali line me right end par. "Exercise details" client page wala exercise drawer kholta hai (video, sets/reps/rest, muscles, prev/next); neeche "Open exercise page" aur "Edit sets and rest".
- **Kyun:** Gautam ka test feedback.
- **Updated:** app/lib/features/library/programs/programs_screen.dart, builder_screen.dart, app/lib/features/trainer/client_profile/cp_plans_parts.dart

### 2026-10-21 · Program builder Save changes, leave prompt, week menu, real cover frames, card menu
- **Pehle:** Builder har change turant save karta tha (clients adhoore edits dekhte the), bahar jaate waqt kuch nahi puchta tha, week sirf copy ho sakta tha (delete nahi). Assign ke baad Undo karne par Plan history me "Ended" aur "Replaced" rows aa jaati thi. Card par pata nahi chalta tha program gym ka hai ya kisne banaya. Cover frame tiles nakli the (rang + 0:04, 0:12). Program card ke ⋯ me kam options, "10 weeks" / "days / week" alignment kharab, builder se lautne par list update nahi hoti thi, "+ Add" par tooltip nahi, stepper text cut, Add exercise drawer me play icon.
- **Ab:** Builder me Save changes / Discard; bahar jaane par "Save your changes?" (Save / Don't save / Cancel), browser tab band karne par bhi warning. Week ka ⋯ menu: Copy, Add empty week, Delete week. Same din assign + undo (kuch log nahi hua) = koi history nahi, purana plan wapas Current; Assign se hataya to "Unassigned". Card par Gym / By you / By Aman tag, builder me "Made by …". Cover frames video se asli stills (ffmpeg) ya YouTube ke stills. Card menu: Open, Rename, Assign, See assigned clients, Duplicate, Archive, Delete; cards same height; list refresh; tooltips; drawer rows me picture + "Dumbbell · 3 × 8–12".
- **Kyun:** Gautam ke 2026-10-21 ke messages aur screenshots.
- **Updated:** backend/apps/training (frames.py, models, serializers, services, views, migrations 0005–0006), requirements.txt, tests/test_exercises.py, tests/test_programs.py, app/lib/core/leave/*, app/lib/app/router.dart, app/lib/features/library/** , cp_plans.dart, cp_plans_edit.dart, button.dart, ex_common.dart, docs · Decisions D-42, D-43

### 2026-10-21 · Android build, login from a real phone, login side panel 40 / 60, help sheet speed
- **Pehle:** Android build `checkDebugAarMetadata` par fail hota tha (permission_handler ko compileSdk 37 chahiye, app 36 par tha). Phone par app "offline" dikhata tha: 10.0.2.2 sirf emulator ke liye hai, Android debug build plain http block karta tha, aur dev server sirf localhost par sunta tha. Web login pages ka left panel max 520 wide tha, halka flat blue. "Need help?" sheet `gym/` ka jawab aane ke baad hi khulti thi, isliye der se khulti thi.
- **Ab:** compileSdk 37 (targetSdk / minSdk same). Debug / profile build me http allowed; dev settings koi bhi host accept karti hain; README me real phone ke steps (laptop IP, `--host 0.0.0.0`, Windows Firewall). Left panel window ka 40 %, form wala hissa 60 %; panel ka blue gehra aur chaaron taraf fade hota hai. Help / support sheet turant khulti hai, number aur email baad me aate hain.
- **Kyun:** Gautam ne phone par chalaya aur ye issues bheje (2026-10-21).
- **Updated:** app/android/app/build.gradle.kts, app/android/gradle.properties, app/android/app/src/debug|profile/AndroidManifest.xml, backend/config/settings/dev.py, README.md, app/lib/features/auth/auth_frame.dart, sheets.dart, app/lib/core/theme/colors.dart, docs/memory/README.md, docs/phases/CURRENT.md · Decision D-41

### 2026-10-20 · Exercise library, Exercise page and Add / Edit exercise built
- **Pehle:** Library → Exercises "This page is on the way" dikhata tha. Program builder ka "Exercise details" bhi wahi khali page kholta tha. Backend me built-in exercise badla ja sakta tha, cover image upload nahi tha, "Also works" me note nahi tha, aur Used in me sab trainers ke clients gine jaate the.
- **Ab:** Exercise library board jaisa (picture cards, search, Filter — Muscle / Equipment / Level / Source, chips, Sort, New exercise, ⋯ menu). Exercise page: cover, Default sets and reps, How to / Form cues / Muscles (body map), Video, Details, Used in N programs, Add to program (program + din, har week me add), Delete with Undo. Add / Edit exercise: saare fields, content library se video ya YouTube link (preview ke saath), cover frame ya Upload image, muscles chips aur body map par tap. Built-in exercise read-only ("Duplicate to edit"); custom ke liye "Add custom exercises" chahiye. Trainer ko Used in me sirf apne clients.
- **Kyun:** Gautam: "Banado agla" — Programs ke baad Exercises.
- **Updated:** backend/apps/training/ (models, migration 0004, serializers, views, services), apps/common/seed_data.py, seed_defaults.py, backend/tests/test_exercises.py, app/lib/features/library/exercises/, lib_common.dart (filter), app/lib/app/router.dart, core/widgets/select.dart, tabs.dart, core/theme/colors.dart, client/train/train_parts.dart (tappable body map), docs/screens/status.md, docs/phases/CURRENT.md, docs/architecture/api-endpoints.md, docs/memory/README.md · Decision D-40

### 2026-10-20 · Programs page and Program builder built
- **Pehle:** Library → Programs "This page is on the way" dikhata tha. Backend me trainer naya program bana sakta tha par use build nahi kar sakta tha (edit ke liye "Edit gym templates" chahiye tha). Program cards par sab trainers ke clients dikhte the, aur trainer ka Assign dusre trainers ke clients ko program se hata sakta tha. Delete ka Undo nahi tha.
- **Ab:** Programs page board jaisa (cards, Active / Archived, search, New program, ⋯ menu, Undo). Program builder: weeks, 7 din ka grid (phone par list), din ka panel, exercise table (phone par cards), sets / rest modal, Edit for this program, Add exercises, Assign, Assigned clients, rest day, coach note — har change turant save, Undo ke saath. Trainer apne banaye program badal sakta hai; Vimal ke program read-only hain "Duplicate to edit" ke saath. Cards aur Assign me trainer ko sirf apne clients. Delete → Undo clients ko wapas program par laata hai. Demo me 5 aur programs (ek archived).
- **Kyun:** Gautam: "Ab aage ka karo" — TrainerMoreMobile ke baad Library screens, Programs se shuru.
- **Updated:** backend/apps/training/views.py, services.py, serializers.py, seed_demo.py, backend/tests/test_programs.py, app/lib/features/library/ (lib_common, programs/), app/lib/app/router.dart, app/lib/core/widgets/overlays.dart (menu sub line), app/lib/core/theme/colors.dart, app/lib/core/icons/app_icons.dart, docs/screens/status.md, docs/phases/CURRENT.md, docs/architecture/api-endpoints.md, docs/memory/README.md · Decision D-39

### 2026-10-20 · Trainer More tab (phone) built; Check-ins badge everywhere
- **Pehle:** Trainer ke phone par More tab "This page is on the way" dikhata tha. Bottom bar ka Check-ins badge sirf Dashboard ya Check-ins kholne ke baad aata tha (More, Calendar, My profile seedha kholne par nahi). Log out karke dusre user se login karne par purana badge reh sakta tha.
- **Ab:** More page board jaisa: upar profile card (→ My profile), Library group (Programs, Exercises, Nutrition & foods, Habits & supplements, Content library), neeche laal Log out ("Log out?" confirm). Badge app khulte hi load hota hai, har trainer page par dikhta hai, aur naye login par khaali se shuru hota hai.
- **Kyun:** Gautam ka order: My profile ke baad TrainerMoreMobile. Board me badge More page par bhi hai.
- **Updated:** app/lib/features/trainer/more/more_screen.dart, app/lib/app/router.dart, app/lib/app/shell/app_shell.dart, app/lib/core/theme/colors.dart, docs/screens/status.md, docs/phases/CURRENT.md

### 2026-10-20 · My profile (phone) — layout fixed; date-proof tests
- **Pehle:** Phone par My profile ke header me speciality, experience, access aur last login ek hi line me chipke the; stats 4 alag cards; details do column me tight; tab strip scroll hone par khula tab dikhai nahi deta tha (link se tab kholne par error bhi). Device dates "Wed 14 oct" (month chhota). Tablet (600–819) par naam "Aman Ver…" kat jata tha. 7 backend tests kuch dates par fail hote the (seed data ka measurement period aaj ko cover karta tha) aur PDF test `pypdfium2` ke bina.
- **Ab:** Header teen saaf lines me; stats ek card me 2 × 2; details label-left / value-right rows; tab strip khule tab ko beech me le aata hai; "Wed 14 Oct". Tablet ke liye alag header (naam pura, button right). Tests kisi bhi date par pass (`fresh_measure_period` fixture), device date ka naya test.
- **Kyun:** Gautam (18 Oct): phone par details, cards, buttons theek se fit aur line me hon. Tests green hone chahiye push se pehle.
- **Updated:** app/lib/core/widgets/tabs.dart, app/lib/features/trainer/me/me_screen.dart, me_common.dart, backend/apps/trainers/me.py, backend/tests/*, docs/screens/status.md, docs/phases/CURRENT.md, docs/rulebooks/local-setup.md

### 2026-10-18 · Docs — handoff for a new Claude account
- **Pehle:** Handoff sirf `docs/phases/CURRENT.md` me tha; kaam ka tareeka, parked items aur artifact links alag-alag jagah the.
- **Ab:** `docs/HANDOFF.md` me sab ek jagah: app, kya bana / kya baaki (board names), parked Daily summary + Gym news, Gautam ki preferences, design canvas artifacts, kaam kaise hota tha, naye project ke instructions aur pehla message.
- **Kyun:** Gautam project ko dusre claude.ai account se continue karenge.
- **Updated:** docs/HANDOFF.md, CLAUDE.md, docs/phases/CURRENT.md

### 2026-10-18 · My profile — drag and drop fixed, Edit details; workout row gap; dashboard Done in ⋯
- **Pehle:** Web par upload modal me file drop karne se browser use naye tab me khol deta tha. Document ki details badalne ka seedha button nahi tha (sirf Replace file). Workout editor me exercise naam aur Sets wali line me zyada gap. Viewer footer (Edit details / Replace file / Delete) "RIGHT OVERFLOWED BY 35 PIXELS". Dashboard Today row me alag Done button, "Clients who need you" chips wrap hote the, Activity card me View all nahi.
- **Ab:** Upload modal khula ho to page par kahin bhi file chhodo, app use le leta hai (web: apna drop listener, desktop: desktop_drop). Document card par `Edit` aur viewer me `Edit details` (naam, type, dates, kaun dekhe; file tab tak wahi jab tak naya na chuno). Naam aur Sets line ka gap 2 px. Viewer footer: do buttons barabar jagah, Delete ab icon (koi overflow nahi). Dashboard: Done ab ⋯ menu me "Mark as done", chips sideways scroll, Activity card me `View all` → My profile · My activity.
- **Kyun:** Gautam ka 18 Oct feedback.
- **Updated:** me_docs.dart, me_pick_web.dart, me_pick_io.dart, cp_plans_edit.dart, dashboard_screen.dart

### 2026-10-18 · Trainer — debug crashes, plan editors, My profile uploads, Daily summary / Gym news
- **Pehle:** Calendar debug mode me crash ("LayoutBuilder does not support returning intrinsic dimensions"), New session ka Starts row debug me overflow. Workout editor me note ek alag line me, rows unchi. Phone par editor ke Back / Cancel / Save ajeeb jagah. Add food me galti se add hua food hata nahi sakte the. Alternatives me "0.5 × 1 katori", grams nahi. Your access card simple. Daily summary / Gym news toggles kuch nahi bhejte the. Upload me drag and drop nahi, phone par sirf photos, PDF ka page nahi dikhta tha.
- **Ab:** Calendar ka grid fixed height (crash gaya), Starts row fit. Note ⓘ icon ke tooltip me, rows chhoti. Teeno editors me ek `PlanEditBar` (phone: ek row, icon Back / Reset, Cancel, Save poori jagah), phone day strip me saare 7 din. "✓ Added" dabao to food hat jata hai (web par hover = Remove). Amount "½ katori", "1½ katori · 225 g", alternative rows me grams · kcal · P / C / F, popover window ke andar scroll. Your access card naya. Daily summary roz 8:00 baje (bell, push, email; dashboard ke numbers), Gym news admin post kare to trainers ko (admin screen baad me). Drag and drop, phone par PDF/JPG/PNG, PDF ke pages viewer me (zoom, page). Saare trainer pages debug mode me check.
- **Kyun:** Gautam ka 18 Oct feedback (debug me test karte hain).
- **Updated:** calendar cal_grid, cal_drawers; client_profile cp_plans_edit, cp_plans_meal_edit, cp_plans_supp_edit, cp_plans_parts; me me_tabs, me_docs, me_pick_io; pubspec (file_picker, desktop_drop, pdfrx); backend nutrition/swaps.py, notifications (staff.py, models, views, urls, serializers, reminders, migration 0003), trainers/me.py, config settings (beat); tests test_team_notices · Decision D-38 (update)

### 2026-10-17 · Trainer — Calendar and My profile built
- **Pehle:** Trainer ke Calendar aur My profile pages nahi bane the. Admin Trainers table me Aman ki average adherence 50 % (baaki jagah 56 %).
- **Ab:** Calendar: Week / Day, 4 stats, session panel (Open profile, Reschedule, Mark as done, Cancel + Undo), New / Move session drawer clash check ke saath, My working hours; phone par day strip. My profile: Overview, Documents (upload, viewer, replace, delete), What clients see (9 toggles + preview), My access (Ask for more access), My activity, Account (password, devices, notifications), Edit my details. Numbers dashboard aur admin table jaise. Adherence ab har jagah same.
- **Kyun:** Gautam: "Agla: Trainer Calendar, phir My profile."
- **Updated:** app/lib/features/trainer/calendar/*, me/*, router.dart, core/theme/colors.dart, core/icons/app_icons.dart; backend scheduling (models, views, migration 0002), trainers (me.py, views, serializers, urls, models, migration 0002); tests test_trainer_calendar, test_trainer_me · Decision D-38

### 2026-10-17 · Client profile round 3 — Portion and swaps, supplement copies, setup panel
- **Pehle:** Add food / Add exercise / Add superset drawers me rows me bahut jagah, line nahi, aur poora drawer scroll hota tha. Meal editor me sirf Portion panel tha (swaps nahi), tablet par dikhta hi nahi tha. Food ke swaps sab clients ke liye ek (Food.swaps); supplement plan bhi sab clients ka ek. Workout editor me 900–1100 px par "RIGHT OVERFLOWED BY 8 PIXELS". Forms tab me lamba onboarding card poora page scroll karta tha, photos nahi dikhte the. Meal log amount "2 pieces". Adherence ka meals a day master plan se. Setup ka left panel gehra neela, poora panel scroll hota tha; Training experience tabs pheeke, text boxes me placeholder nahi.
- **Ab:** Drawers: compact rows, beech me line, tabs + search upar ruke rehte hain, sirf list scroll (`showAppDrawer(fixedBody: true)`). Board ka *Portion and swaps* panel: Amount − n +, units menu ("UNITS OF …", Grams, ✓, "+ Add a unit in the food library"), "Swaps Riya may use" (match %, ×), "+ Add alternative" (Same group / All foods, "Amounts give the same calories as …"), rows par "N swaps" badge aur "Was: …" line; tablet par side panel, phone par sheet. Swaps har client ki copy me alag. Supplements: "Edit for Riya" editor, apni copy, Reset to master. Workout editor kisi width par overflow nahi. Forms: answers card ke andar scroll, completed form me 3 start photos (tap = full screen, print me bhi). Amount "2 pieces (80 g)". Adherence / Overview / Logs / check-ins client ki copy aur us din ke meals se. Setup panel baaki account pages jaisa light, sirf steps list scroll (kinaron par fade), current step dikhta rehta hai; experience tabs saaf selected state, har box me placeholder. Onboarding 9/9 ke baad Overview "4 of 5" nahi dikhata.
- **Kyun:** Gautam ka 17 Oct (09:43, 09:45, 09:55) feedback.
- **Updated:** cp_plans_meal_edit, cp_plans_edit, cp_plans, cp_plans_supp_edit (new), cp_forms, cp_forms_print, cp_logs_detail, auth_frame, setup_screen, core/widgets/overlays; backend nutrition (swaps.py, models, serializers, services, views, migration 0005), habits (models, views, migration 0003), clients (metrics, logs, overview, account, views), checkins (client_forms, review, client_page), notifications/reminders; tests test_meal_item_swaps, test_supplement_copy, test_meal_adherence_copy · Decision D-37

### 2026-10-17 · Client profile feedback — tooltips, Check-ins fit, logs, history, content, demo data
- **Pehle:** Screen ke kinare par tooltip bahar chala jata tha. Check-ins page khud scroll hota tha aur chhoti width par client ka naam nahi dikhta tha. Workout volume me body weight sets 0 the, meal amount "2 1 piece" dikhta tha, range menu ke options kat rahe the, Custom dates poora page leta tha, Compare plans ek plan par band tha, Journey badge poori width me failta tha, "Remind his to open it". Kuch demo clients (Aditya, Neha, Vikram) ke workouts join se pehle aur ek din me do baar the (Workouts 16/4).
- **Ab:** Tooltip hamesha screen ke andar (8 px), jagah na ho to doosri side. Check-ins window me fit, chhote panel me Open profile sirf icon aur numbers 2 column. Volume me body weight + extra load. Amount "2 pieces", "150 g". Range menu poora dikhta hai, Custom dates chhota modal. Compare: plan ya period (Previous / Last 30 days, plan ka pehla / doosra hissa, custom). Export band (comment). Badges text jitne chaude. "Remind him / her / them". Content assign list ~6 rows, andar scroll. Demo data: join se pehle ke logs aur ek din ke double workouts hata diye, seed ab dobara nahi banata.
- **Kyun:** Gautam ka 17 Oct feedback (screenshots ke saath).
- **Updated:** core/widgets/tooltip.dart, features/trainer/checkins/*, client_profile cp_logs*, cp_common, cp_history, cp_content*, cp_plans_assign / parts / meal_edit (badges), backend training services (volume), clients/logs (compare ranges), content/client_tab, seed_demo · Decisions D-34, D-36

### 2026-10-17 · Onboarding — Gautam ka coaching form, answers profile par
- **Pehle:** Setup ke 5 steps (goal, about, schedule, health, food) the; answers sirf `onboarding` JSON me. About card me Experience, Diet, Trains at, Daily activity, Wake-up "—" aate the aur Edit profile me ye fields the hi nahi. Age kahin calculate nahi hota tha.
- **Ab:** Setup = Gautam ka Google Form, 9 steps me (goal, about you, training, health, food, day of eating, supplements & medicines, measurements & photos, last step + terms "I agree"). Har answer client profile ka field hai; weight pehla weigh-in, measurements pehli Measurement, photos "Start photos" set. Age date of birth se banti hai. Onboarding form (admin edit kar sakta hai) ke questions `profile_key` se field se jude hain; naya question bina key ke last step me poocha jata hai aur Forms → Onboarding questionnaire me dikhta hai. Edit profile drawer me naye sections: Training, Health, Food and lifestyle, Supplements and medicines. About card ki values server se (`about.items`). Demo clients (Riya, Aditya…) ke saare answers seed me.
- **Kyun:** Gautam: "jab real user add karenge tab sari details kaha se aaegi… onboarding change bhi ho sakta hai… app me mock data nahi hona chahiye, sab ache se edit… calculate hona chahiye." Card par chuna: poora form.
- **Updated:** backend apps/clients (models, onboarding.py new, serializers, views, overview, history), checkins (Question.profile_key, defaults, client_forms, serializers, views), accounts/serializers (`setup_total`), seed_demo, migrations clients/0005 + checkins/0006, tests/test_onboarding.py, tests/test_onboarding_profile.py; app auth/setup/*, auth_frame.dart, pending_screen.dart, app/services.dart, trainer/clients/clients_parts.dart, client_profile/cp_overview.dart, cp_forms.dart; docs data-model, api-endpoints, memory · Decision D-36

### 2026-10-17 · Client profile → Plans — meal plan client copy, per-day meals, workout list editor
- **Pehle:** Meal plan "Edit for X" sirf ek "version note" modal kholta tha; day strip badalne par meals same rehte the. Workout editor ek chauda table tha. Exercise drawer ka video naye page me khulta tha. Edit habits me sirf add / delete. Assign drawer ke tabs poori width, list ke rows alag box, preview sirf doosra plan chunne par; workout plans ka level nahi tha.
- **Ab:** Meal plan "Edit for X" = editor (board `pe.meal`): har din ke meals, food add / remove, amount + unit, meal rename / time / remove / add, "Apply to every day". Client ki apni copy (`MealPlanAssignment.custom_plan`, `Meal.weekday`), master nahi badalta; Reset to master copy hata deta hai. Client app ka Food tab usi din ke meals dikhata hai. Version note modal hata diya. Workout editor: din ke exercises ki list (sets × reps, RPE, tempo, rest, load, note) + Swap / Edit / Remove; Edit drawer (Previous / Next). Coach note 4 line. Exercise drawer me video / YouTube wahi chalta hai, picture full screen, link ka label. Edit habits me har habit ka Edit (target, kitni baar, din, note) sirf us client ke liye. Assign drawer: tabs content jitne, list board jaisi (lines, ~6 rows phir scroll), Level filter + row me level, current plan ka preview. Assign plan ▾ menu me icons. `Program.level`.
- **Kyun:** Gautam ka 17 Oct feedback (Plans tab screenshots).
- **Updated:** app client_profile/cp_plans*.dart, cp_plans_meal_edit.dart (new), cp_screen.dart, core/theme/colors.dart (`pickLine`); backend nutrition (models, services, views, serializers, 0004), habits (models, views, 0002), training (Program.level, 0003), notifications/reminders.py, seed_demo; tests/test_client_meal_copy.py; docs data-model, api-endpoints

### 2026-10-17 · Trainer — Client profile (9 tabs) aur Check-ins
- **Pehle:** My clients / dashboard se "View profile" holding page kholta tha. Check-ins page nahi tha. Daily check-in ka review weekly jaisa dikhta tha (Weight, Change…). Notes ka Undo kisi bhi client ka note wapas la sakta tha (id se).
- **Ab:** Trainer Client profile ke saare 9 tab board jaise (Overview, Plans + assign + workout editor, Logs + Compare plans, Progress, History, Content, Forms + client copy, Activity, Notes). Check-ins page: list + review panel, phone par alag page. Daily check-in par Sleep / Energy / Workout / Steps; har number hara (behtar) / laal (kharab). Sidebar Check-ins count. Notes restore sirf usi client ke notes me. Tab title ab build ke beech nahi badalta (console error gaya).
- **Kyun:** Gautam: "ache se cleint profile me pura kar dena .. ye ho jane ke baad checkins wala start kar dena".
- **Updated:** app features/trainer/client_profile/*, features/trainer/checkins/*, app/router.dart, app/app.dart, core/theme/colors.dart; backend clients (history, logs, overview, views), checkins (review, views, client forms, staff logs, tasks), nutrition, habits, training, content, activity, common/mixins; tests; docs behaviour §3.3 §3.6, status · Decisions D-34, D-35

### 2026-10-16 · Fields sirf sahi type lein; Filter side menu; Export band; tab title + favicon
- **Pehle:** Mobile, kg, cm jaise fields me letters bhi type ho jaate the. Edit details me Date of birth haath se `DD / MM / YYYY` likhna padta tha. My clients Filter me group par click karke doosra menu usi jagah khulta tha. Export aur select boxes the. Browser tab me hamesha "twv" aur Flutter ka default favicon.
- **Ab:** Poore app me field apne keyboard type se input leta hai (`core/util/input_rules.dart`): phone = sirf 10 digit, number = sirf digit, decimal (kg, cm) = digit + ek `.` aur 2 decimal, email = bina space. Save par Mobile 10 digit (6–9) aur Email format check — Edit details, Edit profile (client), Join. Join me Mobile ke aage `+91`. DOB date picker se. Filter board jaisa: row par value + `›`, options side me. Export + checkbox comment kar diye. Tab title page ka naam ("My clients · Train With Vimal"), favicon aur app icons TWV logo se.
- **Kyun:** Gautam: "export ... comment kar do", "date sleect ka option rakho", "number ki ho to number hi aae ... mobile 10 digits ... emails bhi", "filter esi banao", "faviicon laga do ... page ka uper name".
- **Updated:** app core/util/input_rules.dart, core/widgets/input.dart, client.dart, overlays.dart (`showFilterMenu`), app/page_title.dart, app.dart, web/index.html, manifest.json, favicon + icons, features/trainer/clients/*, auth/join_screen.dart, client/more/more_sheets.dart, client/food/food_parts.dart; docs behaviour §3.2 · Decision D-33

### 2026-10-16 · Trainer — My clients
- **Pehle:** Trainer ke liye My clients page nahi tha (holding page). Clients API me Next check-in aur Last active nahi the; Next check-in filter sirf Overdue tha.
- **Ab:** My clients (web table + phone list) board jaisa: tabs + counts, search, Filter, Export CSV (list ya selected), select boxes, ⋯ menu (View profile, Edit details drawer), 8 rows ka pager. API me `goal_label`, `next_checkin`, `last_active`; filter `today` / `week` / `overdue` column wale rule se; export `ids=` se selected. Top par AV nahi.
- **Kyun:** Gautam: "ab aage ka karo" (next trainer board).
- **Updated:** backend clients/serializers.py, views.py, filters.py, tests/test_my_clients.py; app features/trainer/clients/*, core/widgets/select.dart + pager.dart, core/util/save_file*.dart, router, colors, pubspec (web); docs behaviour §3.2, status, CURRENT · Decision D-32

### 2026-10-16 · Trainer dashboard layout; check-in photos; Open in YouTube jagah
- **Pehle:** This week right column me, Activity uske neeche 6 rows + Show more. Web top par New session ke paas `AV` profile button. Review drawer ki photo click nahi hoti thi. Exercise guide me "Open in YouTube" video ke neeche alag line me tha.
- **Ab:** This week left (Clients who need you ke neeche), Activity right me Check-ins ke neeche, latest 10, Show more nahi. Web par AV button hata diya. Photo click → full screen viewer. Exercise guide card ki neeche wali line me right side "Open in YouTube" (pehle wahan "YouTube" likha tha).
- **Kyun:** Gautam: "this week ye left me aajae... activity thoda uper... show more na ho latest 10", "image open karni ho to... view karne ka option", "AV likha hai na... hata do", "open in youtube wala thoda galat jagah hai".
- **Updated:** app trainer/dashboard/*, core/widgets/media.dart (OpenInYoutube), client/train/train_parts.dart; backend trainer_home.py (10 rows); docs behaviour §3.1, status, D-31

### 2026-10-16 · Trainer dashboard Activity card, stats, date select; client video, PDF aur guide text
- **Pehle:** Exercise guide / Library me YouTube box debug web par laal error deta tha. Review drawer ke andar `Open profile` par laal screen (`_dependents.isEmpty`). Trainer stats cards 80 px fixed the, number 4 px kat jata tha. New session ka Day list upar khulke screen ke bahar chala jata tha. Demo PDF sirf plain text tha, guide ka text chhota aur halka tha. Dashboard par activity ka koi card nahi tha.
- **Ab:** YouTube player start na ho to still + "Open in YouTube" (error nahi). Drawer pehle band hota hai, phir profile khulta hai; text controllers animation ke baad free hote hain (New session modal me bhi). Stats: 4 barabar cards (patle page par 2 × 2), height content jitni. Menu jis taraf jagah ho us taraf khulta hai, screen me rehta hai, scroll hota hai, chuna hua row dikhta hai. Naya **Activity** card (trainer + uske clients, Show more). "Eating out on a fat loss plan" ab asli designed 6-page PDF; article text 15 / 1.7, headings aur bullets.
- **Kyun:** Gautam ke screenshots: "excercise video modal me video me", "open profile clcik kiya to ye red error", "stats ache karo", "date select wala acha karo", "ek aur activity card", "pdf wala example rakho", "guide ka likhavat acha karo".
- **Updated:** backend activity/trainer_home.py, dashboard.py, urls.py, seed_demo (+ demo_media/eat.pdf, eat.html, scripts/demo_pdf.js), tests/test_trainer_dashboard.py; app core/widgets/media.dart, overlays.dart, colors.dart, trainer/dashboard/*, client/library/library_sheet.dart; docs behaviour §3.1, status, CURRENT · Decision D-31

### 2026-10-16 · Trainer — Dashboard; trainer, admin aur client ke numbers ek jaise
- **Pehle:** Trainer dashboard ka page nahi tha (holding page). "Check-ins to review" har jagah alag gina jata tha: dashboard API weekly + monthly, Check-ins page weekly + daily + monthly, admin Trainers table weekly + daily. "Feeling low" purane low din se bhi aa jata tha jabki client ke latest check-in 4 / 5 the. Trainer aur client ke same paths (`/checkins`, `/more`, `/habits`) ek hi screen kholte the.
- **Ab:** Trainer Dashboard (web + phone hero) board jaisa: stats, Today (Done, ⋯ menu, Cancel + Undo), Clients who need you (chips, Remind + Undo, ek client ek row), Check-ins to review + review drawer (reply, quick replies, Undo), This week, bell, New session. Ek hi check-in queue sab jagah (dashboard, Check-ins page, sidebar badge, My profile, admin dashboard, Trainers table) — test check karta hai ki numbers same hain. Feeling low sirf latest check-in se. Router me trainer ke apne pages. Drawer ab board wale `.drawer` jaisa. Aman ke liye demo din (`seed_demo`).
- **Kyun:** Gautam: "ab trainer ke banane start karo", "data match hone chahiye sabhi... client admin trainer... kahi ulta na ho".
- **Updated:** backend activity/trainer_home.py (new), dashboard.py, checkins/queue.py + review.py (new), checkins/views.py, trainers/views.py, clients/metrics.py, seed_demo, tests/test_trainer_dashboard.py; app features/trainer/dashboard/*, router, app_shell, overlays (drawer look, modal width, menus on root overlay), button (filled icon), avatar (initials), colors, app_icons, assets/ill/trainer_hero.svg; docs behaviour §3.1, status, CURRENT, memory · Decision D-30

### 2026-10-16 · Client — About page, Home hero
- **Pehle:** About page nahi tha. Phone Home par plain top line (date, Hey Riya, bell) tha; hero wala design choose nahi hua tha. Gym ka support time code me "6 am to 10 pm" likha tha.
- **Ab:** About page (`/more/about`, Help & about se): app card + version copy, Vimal ka coach card (stats ke saath), Contact (WhatsApp, Call, Email, Website, Support hours), App (What's new, Rate the app, Terms, Privacy, Open-source licences). Contact aur coach ki baatein gym settings se aati hain (admin badal sakta hai). Phone Home ab hero wala: blue hero status bar ke neeche tak, "Hey Riya", aaj ka workout + "3 of 5 workouts done this week", runner picture, week strip hero par overlap.
- **Kyun:** Gautam: "client about banado... homehero ye hero wala rakhna hai".
- **Updated:** backend gym (models + migration 0002, serializers, views `gym/`), seed_defaults, clients/account.py, tests/test_client_about.py; app about_screen.dart, more_parts (MoMenuRow info row), more_sheets (About row), router, home_screen (hero), app_shell (no top safe area on client Home), colors, app_icons, assets/ill/hero_run.svg; docs behaviour §4.1 / §4.12, status, CURRENT, memory · Decision D-29

### 2026-10-16 · Media — YouTube app ke andar, chhoti picture, demo videos
- **Pehle:** YouTube video ki sirf still dikhti thi aur tap par YouTube khulta tha. Library me picture pura modal le leti thi. Gautam ki machine par ffmpeg nahi tha, isliye seed ke videos me file nahi bani ("Video not uploaded yet").
- **Ab:** YouTube video Library sheet aur Exercise guide ke andar hi chalta hai (iframe / web view, YouTube ka full screen button), neeche `Open in YouTube` link. Chapters embedded video ko seek karte hain. Picture box chhota (Library 240 / web 300), puri picture dikhti hai, tap par full screen. Demo videos ab code ke saath aate hain (`apps/common/demo_media`), seed bina ffmpeg ke chalta hai aur bina file wale videos bhar deta hai. Walking Lunge ab YouTube link hai. Jahan web view nahi hai (Windows desktop) wahan YouTube ki still + play button dikhta hai jo YouTube kholta hai, red error nahi.
- **Kyun:** Gautam: "video yt ka ho ya uploaded, isi me show karo... dusre page me na jae... yt pe jana ho to option do", "image itni badi height na le".
- **Updated:** app pubspec (youtube_player_iframe), core/widgets/media.dart (YoutubeBox), library_sheet.dart, train_parts.dart; backend content/library.py (media_of youtube), seed_demo + demo_media, tests; docs behaviour §4.2 / §4.10, status, CURRENT, memory · Decision D-28

### 2026-10-16 · Media — PDF pages, video, pictures, exercise media, links
- **Pehle:** PDF me sirf coach ka page outline dikhta tha; video me seek / full screen nahi tha; picture zoom nahi hoti thi. Exercise guide me video ki jagah sirf ek dark box tha jo Library par le jata tha, picture ka option hi nahi tha. Reference web link share nahi kar sakte the.
- **Ab:** PDF ke asli pages dikhte hain (server par picture bante hain), tap par full screen zoom aur swipe. Video me seek bar aur full screen (chalta rehta hai). Picture tap par full screen zoom. Exercise guide me exercise ka video yahin chalta hai ya picture dikhti hai; sirf YouTube ho to uski still aur YouTube khulta hai. Details me `Video / picture` row. Naya content type **Link**: Library me `Links` filter, sheet me site + `Open link`. Demo: Leg Press, Walking Lunge video, Romanian Deadlift picture, Riya ke liye ek healthline link.
- **Kyun:** Gautam: "pdf, media (image / videos), article ache se open ho", "excercise me video ya image ho to", "yt links, videos aur reference links bhi honge".
- **Updated:** backend content (pdf_pages.py, library.py, models + migration 0003 link_url / kind link, views), training serializers / views (media), seed_demo, requirements.txt (pypdfium2), tests; app core/widgets/media.dart, library sheet / screen / model, train parts / model / screen, colors, app_icons; docs behaviour §4.2 / §4.10, status, CURRENT, memory · Decision D-27

### 2026-10-16 · Library — client ka Library page bana
- **Pehle:** `/library` ka page nahi tha; More aur sidebar ka Library link khali page par jata tha. Coach share ke saath note nahi likh sakta tha.
- **Ab:** Library page phone + web board jaisa: progress, search, filters, New / Done / Saved, coach ke notes. Item kholne par video (chapters, end par done), PDF (pages, Download), image (Save image), article. Save for later aur Mark as done offline outbox se, Undo ke saath. Coach share me note de sakta hai, aur share program / meal plan se aaya bhi dikh sakta hai.
- **Kyun:** Gautam: "ab aage ka karo ache se" — agla client board Library tha.
- **Updated:** backend content (models + migration 0002, library.py, views), common/media.py (dev video seek), seed_demo, tests/test_client_library.py; app features/client/library, router, video_player; docs behaviour §4.10, status, CURRENT, memory · Decision D-26

### 2026-10-16 · Tabs — har width par chhote (label jitne)
- **Pehle:** Grey tab bars (My account ke All / Unread, Food ke My plan / Food log aur All / Recent / My foods, Progress ke Weight / Body / Strength, History ranges, photo poses) phone par aur kuch web par bhi poori width me faile rehte the.
- **Ab:** Ye sab tab bars har width (390 se 1440) par label jitne chhote, left me. `MoTabs`, `PxTabs`, `TwoTabs` ka default ab compact hai.
- **Kyun:** Gautam (screenshot, 2026-10-16): "ye tabs chote karo... kahi bhi ho tabs... fir width pe ho".
- **Updated:** app more_parts / more_screen, progress_parts / progress_screen / progress_pages / progress_sheets, train_parts, food_screen / food_log_screen; docs/memory/README.md

### 2026-10-16 · More / Progress round 2: one measurement entry per period, height, History sticky
- **Pehle:** Log measurements sheet me Today / Yesterday / 2 din pehle ki chips thi, roz naya entry ban sakta tha. Web My account me Your plan card tha (sidebar me wahi links already hain). Coach Details me `Open check-ins` button tha aur daily check-in ka zikr nahi tha. Edit profile me height nahi thi. First day vs now me sirf weight, waist, hips, body fat. History web par poora page scroll hota tha.
- **Ab:** Measurements ek period (photo cadence, 2 hafte) me ek entry: date chips hat gayi, sheet batata hai "This period · logged Thu, 15 Oct · next one due Sun, 1 Nov", dobara log karne par wahi entry badalti hai (My activity me change line), neeche "Your entries" dates ke saath. Check-in measurements tabhi poochta hai jab is period ki entry nahi hai. History (Weight filter) me "Measurements · 6 logged" har change ke saath. Web My account se Your plan card hata. Coach Details: Open check-ins hata, "Daily check-in · Every day · reminder at 9:00 pm / sent today" row (card aur sheet dono me). Edit profile me Height (cm), My activity me "Height 162 cm → 165 cm". First day vs now me har measurement (biceps bhi). History web: upar ka hissa aur Summary jagah par, sirf list scroll. My activity aur Notifications (phone + web): header, tabs / filters ruke rehte hain, sirf list scroll. Web My account ke title par bell nahi (Notifications tab hai). My activity me 0 wale step / water / sleep logs nahi aate.
- **Kyun:** Gautam ka feedback (screenshots, 2026-10-16) aur decision card "Period me ek baar".
- **Updated:** backend accounts serializers / views (height), checkins services (`measure_entry`, `next_measure_due`) / views / progress / client_page, clients/account.py (daily), tests; app more_screen / more_sheets / more_model, progress_screen / pages / sheets / model; docs behaviour §4.7 / §4.11, status · Decision D-25

### 2026-10-16 · More tab, change lines, measurements in the check-in, photos every 2 weeks
- **Pehle:** More tab sirf "This page is on the way" + Log out tha. Past date ka measurement / weight badalne ka kahin record nahi tha. Measurements sirf Progress ke Log sheet se aate the (weekly form me sawal nahi tha). Check-in har hafte photos maangta tha.
- **Ab:** More (phone) aur My account (web: Overview · Notifications · My activity) board jaisa: profile card + Profile page (Edit sheet: naam, email verify ke baad, mobile, city, DOB), coach card + Details sheet (Add to calendar, Open check-ins), Your plan rows, Notification settings sheet (8 toggles + apne quiet hours, Reset to recommended), Units & preferences, Privacy & data (photo sharing, usage data, Download my data ZIP email se, Delete account 14 din), Help & about (FAQ, Report a problem screenshot ke saath, front desk, Terms), Notifications page (All / Unread, Mark all read + Undo, row sheet: Mark as unread, Delete + Undo), My activity (7 din, filters). Past date ka ya badla hua weight / measurement My activity me aaj ki line banata hai: "You changed measurements for Tue, 13 Oct" · "Chest 92 → 91.5 cm"; late log par "Logged on". Photo weeks (har 2 hafte, coach ka `photo_every_weeks`) me weekly check-in photos ke pehle **Body measurements** step poochta hai, wo Progress me khud save hote hain. Coming up, Next set due, Next measurements sab isi rule par.
- **Kyun:** Gautam: "aage ka karo pages"; "ye change ke log bhi pade"; decision cards "Client side now" (photos every N weeks) aur "Check-in me add" (measurements).
- **Updated:** backend accounts (prefs, ProblemReport), notifications (more kinds, own quiet hours, water / supplement reminders), checkins (photo weeks, measures step, private photos, change lines), clients/account.py + 4 endpoints, migrations accounts 0002, checkins 0004, notifications 0002, clients 0004, tests/test_client_more.py; app features/client/more/*, checkins_weekly / model, progress caption, router; docs behaviour §4.9 / §4.11, status, CURRENT, memory · Decisions D-23, D-24

### 2026-10-16 · Body measurements — client logs any of 12, coach picks the set
- **Pehle:** Measurements me sirf 5 fixed column (chest, waist, hips, arm, body fat) the, aur client unhe log nahi kar sakta tha; sirf seed / check-in se aate the.
- **Ab:** `Measurement.values` ek map hai: neck, chest, abdomen, waist, hips, bicep L / R, thigh L / R, calf L / R (cm) + body fat (%). Client ke liye coach ka set `ClientProfile.measure_keys` (khali = waist, hips, chest, biceps, body fat). Progress → Body tab me `Log` → *Log measurements* sheet (date chips, har measurement ka stepper, sirf badle hue save, Undo). `POST me/measurements/` usi din ki row me merge karta hai, `null` value hatati hai. Check-in ka number answer agar measurement metric hai to wahi measurement ban jata hai. Compare table aur First day vs now naye keys dikhate hain, L / R ek line me ("28.5 · 28.5 cm"). Migration purane columns ka data copy karta hai (arm → dono biceps).
- **Kyun:** Gautam ne measurement list ka screenshot bheja; decision card par "Client side now" chuna. Coach ka checkbox picker aur check-in form me measurement block trainer screens ke saath.
- **Updated:** backend checkins models / serializers / services / views / progress, migrations checkins 0003 + clients 0003, seed_demo, tests/test_client_progress.py; app progress_model / screen / pages / sheets; docs/screens/behaviour.md, architecture docs · Decision D-22

### 2026-10-16 · Progress round 2, Check-ins count, Windows dates
- **Pehle:** Windows par History khulte hi 500 (`strftime("%-I")` Windows par nahi chalta; yahi baaki session / notification texts me bhi tha). Progress / History / Photos / Compare ke tabs board jitne chaude. Progress photos me Compare neeche sticky bar me tha, "Next set due" measurements ki date se aata tha. Past check-ins me total pata nahi chalta tha aur scroll ka ishara nahi tha.
- **Ab:** `dfmt()` helper (apps/common/utils.py) har jagah, aur ek test jo `%-` wapas aane nahi deta. Web par tabs label jitne chhote (`PxTabs.fit`), Progress me Compare tabs ke saath. Progress photos: Compare + "2 of 2 selected" upar, pose tabs ke right (phone par tabs ke saath button, neeche line). "Next set due" = last photo set + 2 hafte, us hafte ka Sunday (`next_photos`). Past check-ins header me *"20 check-ins · 8 sent · 12 missed"* (`history_total`), scrollbar dikhta hai, neeche fade + *"Scroll for older · 20 of 45 shown"*.
- **Kyun:** Gautam ka feedback (screenshots, 2026-10-16).
- **Updated:** backend apps/common/utils.py, checkins/progress.py, client_page.py, scheduling/views.py, notifications/*, clients/metrics.py, habits/views.py, tests/test_dates_portable.py, test_client_checkins.py; app progress_parts / screen / pages / sheets / model, checkins_screen / model; docs/screens/behaviour.md

### 2026-10-16 · Progress — tab, History, Photos, Compare
- **Pehle:** `/progress` par holding page tha. Weight / photos ka API tha, par History, measurements, lifts ka nahi.
- **Ab:** Board jaisa Progress tab (phone + web): goal, Weight / Body / Strength, First day vs now, photos, stats, adherence; sheets Log weight (Undo, milestone), Workouts, Lift, Photo set, Add photos. Naye pages History (range, type, summary, day sheet, paging), Progress photos (do set chuno), Compare (A / B, measurements). API `GET me/progress/` (poora tab), `GET me/history/`, `POST me/photos/` data URL bhi leta hai. Demo me Riya ke measurements aur photo sets.
- **Kyun:** Gautam: "next image ka karo start" — next board ClientProgress.
- **Updated:** backend/apps/checkins/progress.py, views.py, urls.py, seed_demo.py, tests/test_client_progress.py, app/lib/features/client/progress/*, app/lib/app/router.dart, theme colors / metrics, docs/screens/behaviour.md §4.7, status.md, phases/CURRENT.md, memory/README.md · Decision D-21

### 2026-10-16 · Habits — Day / Week tabs chhote
- **Pehle:** Habits & supplements ke Day / Week tabs 34 px oonche, 13.5 px text, tabs ke beech gap nahi.
- **Ab:** Board jaisa: 32 px oonche, 13 px text, 4 px gap, track radius 8, tab radius 6 (web par har tab 110 px).
- **Kyun:** Gautam: "habit and supplement me ye tab thoda chota karo".
- **Updated:** app/lib/features/client/habits/habits_screen.dart

---

### 2026-10-16 · Log food — "Other time" in Add to
- **Pehle:** Log food har food ko kisi plan meal (Breakfast, Lunch…) me daalta tha. Meal times ke bahar khaya khana kisi meal me hi jaata tha.
- **Ab:** `Add to ▾` ke last me `Other time`. Sheet: Name (*"e.g. Evening chai"*), Time (−/+ 15 min, Now / 30 min ago / 1 h ago / 2 h ago; aaj ka, abhi se baad ka nahi), `Use this time`. Phir library, Recent, My foods ya Quick add se jo add ho woh seedha Food log me us time par jaata hai, naam ke saath, hamesha off-plan. Meal card me nahi dikhta. Header me *"Other time · 4:30 pm · off-plan"* (tap = change). Backend: `FoodLogEntry.other_time` (migration nutrition 0003), `POST me/food-log/` `{other_time, logged_at, meal_name}`.
- **Kyun:** Gautam ka idea, card par "Build it" chuna.
- **Updated:** app/lib/features/client/food/food_log_screen.dart, food_model.dart, food_sheets.dart, food_screen.dart, app/router.dart; backend/apps/nutrition (models, services, serializers, migration 0003), tests/test_client_food.py; docs/screens/behaviour.md §4.5, status.md, decisions/0020 · Decision D-20

### 2026-10-16 · Food page round 2 — photo then confirm, extras in the meal, Copy yesterday Undo
- **Pehle:** `Upload photo and mark as eaten` photo chunte hi meal mark kar deta tha, photo badal nahi sakte the. Log food se kisi meal me jo extra khaya (Apple in Breakfast) woh sirf Food log me dikhta tha, meal card me nahi. Copy yesterday ka Undo nahi tha, aur wo aaj ke already logged meal ko dobara copy kar deta tha. Log food (web) par poora page scroll hota tha; tabs poori width me khinche hue the. Rest day par Train card aadhi width leta tha. Daily answers edit karte waqt button "Send to Aman" bolta tha.
- **Ab:** Photo chunne par meal mark nahi hota: photo header me pill ke paas dikhti hai, "Photo ready" bar me Change / × hai, aur alag `Mark as eaten` button photo ke saath log karta hai. Bina photo wala option turant mark karta hai. Logged meal ke ☰ me Add / Change / Remove photo (`photo` op). Meal card me "ALSO LOGGED · OUTSIDE THE PLAN" section (+N kcal), har row tap pe details. Copy yesterday toast me Undo (`POST me/food-log/undo-copy/`), aur already logged meals copy nahi hote. Log food web: header, search, chips, tabs fixed, sirf food list apne card me scroll. Tabs chhote, fit width (phone par full). Rest day = poori width. Edit me button `Save changes`.
- **Kyun:** Gautam ka round 2 feedback (5 screenshots).
- **Updated:** app/lib/features/client/food/*, train/train_parts.dart (`TwoTabs.fit`), train/train_screen.dart, checkins/checkins_daily.dart; backend/apps/nutrition/services.py, views.py, tests/test_client_food.py; docs/screens/behaviour.md §4.5 §4.13, status.md, phases/CURRENT.md, decisions/0020 · Decision D-20

### 2026-10-15 · Food page + Log food built (meal photo, typeable numbers)
- **Pehle:** `/food` aur `/food/log` par "This page is on the way" tha. Mark as eaten ke saath photo nahi ja sakti thi; off-plan ka reason save nahi hota tha; custom food per-100 g maangta tha.
- **Ab:** Combined Food page (strip, calories, This week, Water, My plan / Food log) aur Log food page bane. `Mark as eaten ▾` dropdown: photo upload karke ya bina photo; photo card, food log aur details me dikhti hai. Web par header, strip aur tabs fixed, sirf meal cards scroll. Log food: search, Recent / My foods, + se turant log, portion sheet, Quick add, Create custom food, Off-plan + reason. Har stepper ka number tap karke type ho sakta hai, −/+ bhi rehte hai. Backend: meal photo (`MealDayState.photo`), `FoodLogEntry.reason`, custom food per serving, day view me coach / photo / week done.
- **Kyun:** Gautam: nutrition + meal plan combined page, mark as eaten dropdown with photo, web me tabs static, log food me number field.
- **Updated:** app/lib/features/client/food/* (naya), router.dart, home_parts.dart (`ChRing` colour), home_sheets.dart, colors.dart; backend/apps/nutrition/* (+ migration 0002), common/utils.py, tests/test_client_food.py; docs/screens/behaviour.md §4.5 §4.13, status.md, decisions/0020 · Decision D-20

### 2026-10-15 · Check-ins fixes (Gautam's round) + named photos + autofocus
- **Pehle:** Daily card par `Edit answers` crash karta tha jab sleep ek 5-point scale ho (purane form). Form bhej ke `Back to check-ins` par card abhi bhi "Start" dikhata tha (neeche wala page purana data rakhta tha). Weekly card ek pal "Continue check-in" dikhata, phir "Start weekly check-in" (reload draft mita deta tha). Daily form ka top bar sawalon ke saath scroll hota tha. Past check-ins ki list poore page ko lamba karti thi. Weekly "sent" card me sirf Weight / Change / scale / Photos (chip text, "How was your ener…") aate the. Photos ka sawal hamesha Front / Side / Back (3 photo) leta tha; review / sent par photo nahi dikhti thi; sheet me photo chhoti thi, khulti nahi thi. Login / forgot me cursor field me nahi hota tha.
- **Ab:** Edit answers bheje gaye jawab (`answers`) se bharta hai; purane rows ke numbers sawal ke type ke hisaab se fit hote hain (sleep hours → scale label). Check-ins aur Home outbox ka har sync suun ke reload karte hain; queued check-in aur weekly draft sab pages me ek hi hai, isliye card turant badalta hai aur blink nahi karta. Daily aur weekly form: top bar + progress fixed, sawal scroll. Past check-ins card ki height fixed (phone par screen ka 60%, web 560 px), rows andar scroll, aage ke rows wahi load hote hain. Weekly "sent" card me har sawal pura text, lamba sawal upar aur jawab neeche, aur photos chhote thumbnails. Photo sawal ke `options` = kaun si photos chahiye (jaise `Meal`, `Label`), khali ho to Front / Side / Back; har slot alag naam ka, 1–6 photos. Review aur sent card par thumbnails, sheet me photo badi (contain) aur tap par full-size viewer (swipe / arrows / zoom / Esc). Login, forgot, set password, join aur new email par main field me autofocus.
- **Kyun:** Gautam ke 9 screenshots wala feedback (2026-10-15).
- **Updated:** app/lib/features/client/checkins/*, app/lib/core/widgets/photo_viewer.dart (naya), client.dart (`CaField.autofocus`), colors, home_model.dart, auth screens; backend/apps/checkins/client_page.py, services.py, serializers.py, views.py, tests/test_client_checkins.py; docs/screens/behaviour.md §4.9, docs/decisions/0019 · Decision D-19

### 2026-10-15 · Check-ins page built
- **Pehle:** `/checkins` par "This page is on the way" tha. `me/checkins/` me missed weeks / days, on-time count, weight change, steps / water nahi the; photos sirf multipart se jaate the (offline nahi); Undo nahi tha. Built-in weekly / daily forms ke sawal board se alag the (sleep 5 option, soreness "A bit / Barely").
- **Ab:** ClientCheckin (phone) aur ClientCheckinWeb board jaise: upar 3 numbers, Daily aur Weekly cards, Past check-ins (Weekly / Daily, Missed rows, coach reply), daily form ek page par, weekly form ek sawal ek page + review, photo slots (camera / gallery), draft phone par, Undo, past check-in sheet Newer / Older ke saath. Weekly check-in har Sunday 6:00 pm due. Forms board ke sawal poochte hain (migration). Seed me Riya ke 6 weekly + 10 din ke daily check-ins.
- **Kyun:** Gautam: Habits ke baad agla screen (coordinator ne bola ek ke baad ek screens banate raho).
- **Updated:** app/lib/features/client/checkins/*, router, overlays (sheet title can change), app shell (More lit on More pages), colors, pubspec (image_picker), backend/apps/checkins/* (client_page.py, migration 0002), seed_demo, tests/test_client_checkins.py, docs/screens/status.md + behaviour.md, CURRENT.md, api-endpoints · Decision D-19

### 2026-10-15 · Habits & supplements page built
- **Pehle:** `/habits` par "This page is on the way" tha. `me/habits/` sirf ek din ka data deta tha, week grid ya start date nahi.
- **Ab:** ClientHabits (phone) aur ClientHabitsWeb board jaise: Day / Week tabs, week strip, habits (water, steps, sleep, tick), Details sheets, supplements (Take / Undo / Took it, stock, running low), Week grids. API me `week`, `starts_on`, `set_by`, supplement `group`, `taken_at`, `last_7`. Seed me supplement stock.
- **Kyun:** Gautam: next screen (Home ke "See all" yahan aate hain).
- **Updated:** app/lib/features/client/habits/*, router, colors, backend/apps/habits/views.py, seed_demo, tests, docs/screens/status.md + behaviour.md, CURRENT.md · Decision D-18

### 2026-10-15 · Train — workout options on the banner; toast above sheets
- **Pehle:** Train par chal rahe workout ke banner me sirf Continue tha. Past workout detail me "3 sets" beech me aata tha. Phone par sheet khuli ho to toast sheet ke andar neeche aata tha aur sheet khaali jagah ke saath badi ho jaati thi. Timer sheet kehta tha "Leaving this screen does not stop it".
- **Ab:** Banner / bar par `⋯`: Pause / Resume timer, Finish, Restart, Discard (confirm ke saath). "3 sets" right edge par. Sheet khuli ho to toast upar aata hai, sheet ka size nahi badalta. Timer sheet: "The timer stops when you finish the workout, or when you leave Train. Continue workout starts it again."
- **Kyun:** Gautam ke screenshots (2026-10-15).
- **Updated:** app/lib/features/client/train/*, app/lib/core/widgets/overlays.dart, app/lib/app/router.dart, docs/screens/behaviour.md + status.md · Decision D-17

### 2026-10-15 · Train — day tap, exercise pictures, logger history, Use last time, timer pause
- **Pehle:** Web par exercise guide ke peeche dark patti aati thi. Past workouts sheet me title aur tabs bhi list ke saath scroll hote the. Week strip ke din tap nahi hote the. Exercise row par hamesha dumbbell. Logger ke menu me Past workouts poore workouts dikhata tha. Pichhli values bharne ka koi ek-click tarika nahi tha. Train se bahar jaane par bhi workout timer chalta rehta tha.
- **Ab:** Guide dialog saaf (shadow bahar). Past workouts sheet ka header aur tabs fixed, sirf list scroll. Din pe tap → us din ka workout (Done / Not done / Planned) + Back to today. Video cover / YouTube thumbnail ho to wahi dikhta hai. Logger ka Past workouts sirf us exercise ka, har row par Use these sets; sets box me Use last time (Undo ke saath). Train aur logger se bahar jaate hi timer rukta hai, Continue workout par chalta hai.
- **Kyun:** Gautam ke screenshots (2026-10-15).
- **Updated:** app/lib/features/client/train/*, app/lib/app/shell/app_shell.dart, backend/apps/training/views.py + serializers.py, tests, docs/screens/behaviour.md + status.md, docs/phases/CURRENT.md, docs/architecture/api-endpoints.md · Decision D-17

### 2026-10-15 · Train tab and workout logger built; bottom nav; Android build
- **Pehle:** `/train` par "This page is on the way" tha, workout log karne ka koi screen nahi tha. API me poore workout ko ek saath save karne, "Log more sets" aur effort / note bhejne ka endpoint nahi tha. Android par `flutter run` "Could not close incremental caches" ke saath fail hota tha. Bottom nav 8 px uncha tha.
- **Ab:** ClientTrain(Web) aur ClientWorkout(Web) board jaise bane: week, Today card, coach note, blocks, exercise guide (body map ke saath), Past workouts, logger (sets, −/+, BW, warm-up, delete + Undo, hold timer, rest timer, workout timer, restart, remove / discard), Finish aur Workout done page (effort, note, Send). Har change phone par turant save hota hai aur outbox se jaata hai (offline bhi). Finish ke baad "Log more sets" wahi workout dobara kholta hai; uske baad Discard sirf naye sets hatata hai, purana workout waisa hi rehta hai. Dobara Finish par effort / note nahi mitte. Android: `kotlin.incremental=false`. Bottom nav padding Gautam wali (top 4, bottom 12).
- **Kyun:** Gautam: Home ke baad agla screen. Board ka "He usually replies" ki jagah "You will usually get a reply" (har trainer ke liye sahi).
- **Updated:** backend/apps/training/{models,serializers,services,views}.py, migrations/0002_logger_fields.py, apps/common/seed_data.py, seed_defaults.py, seed_demo.py, tests/test_client_train.py, app/lib/features/client/train/*, app/lib/app/router.dart, app/lib/app/shell/app_shell.dart, core/icons, core/theme, app/android/gradle.properties, docs/screens/status.md, docs/architecture/*, docs/phases/CURRENT.md · Decision D-16

### 2026-10-15 · Home sheets crash on web; toast on the right for tablet / web
- **Pehle:** Web / tablet par Habits ke "Add steps" aur sleep ke "Change" dabane par sheet nahi khulti thi, layout error aata tha ("RenderFlex children have non-zero flex but incoming width constraints are unbounded"). Sheet ka button web par Row me tha, jo poori width wale button ko jagah nahi deta. Toast har screen par neeche beech me aata tha (board jaisa).
- **Ab:** Home ki saari sheets (Add steps, Sleep, Notifications) ka button poori width ka (`footerStretch`), web par bhi crash nahi. Tablet aur web (≥ 600) par toast neeche **right** me, phone par beech me hi. Hot restart par aane wala `sembast_web` `JdbNotificationRevision` error sirf debug ka hai, docs me note kiya.
- **Aur:** Undo wale toast ab 10s rehte hain (pehle 7s), aate waqt smooth fade + slide. Phone par toast poori width ka, tablet/web par 400 wide. Client Home ke upar se RS profile avatar hata diya (phone aur web dono, board me tha).
- **Kyun:** Gautam ne crash bheja, aur kaha web/tablet me toast right bottom me ho; toast zyada der rahe, phone par full width, avatar kahin nahi.
- **Updated:** app/lib/core/widgets/overlays.dart, app/lib/features/client/home/home_sheets.dart, home_screen.dart, docs/screens/status.md, docs/design.md §4.5, docs/rulebooks/flutter.md, docs/memory/README.md

### 2026-10-15 · Client Home built (phone + web)
- **Pehle:** Client login ke baad `/home` par "This page is on the way" aata tha. Home API me week strip, meals list, aane wali habits, check-in ke sawal, coach ka reply aur unread count nahi the. Paani log karne se water habit nahi badhti thi.
- **Ab:** ClientHome aur ClientHomeWeb board jaise bane: week strip, workout card, water, food, habits, supplements, coach card, Coming up, saari sheets (Notifications, Log food, workout preview, Add steps, Sleep) aur toasts Undo ke saath. Web par bell ka dropdown. Har log outbox se jaata hai (offline bhi). `me/home/` me naye fields; water log ab water habit bhi update karta hai. `seed_demo` Riya ke liye supplements, session, coach reply, notifications aur "Sleep 7 hours" habit banata hai. Naya habit "Sleep 7 hours" defaults me.
- **Kyun:** Gautam: login ke baad client ka Home page se shuru karo.
- **Updated:** backend/apps/activity/dashboard.py, nutrition/services.py, common/seed_data.py, common/management/commands/seed_demo.py, tests/test_client_home.py, app/lib/features/client/home/*, core/widgets/client.dart (dark + web small button), core/widgets/overlays.dart (water toast icon), core/theme/colors.dart, core/icons/app_icons.dart, app/router.dart, docs/screens/status.md, docs/phases/*

### 2026-10-15 · Login boards — last 3 checked; text line height
- **Pehle:** ClientLogin, ClientLoginWeb, ClientWelcome Partial the. Desktop setup panel me neeche ka "Only you and your coach see your answers" card nahi tha, steps 12 px door the (board 4). Finish later sheet me buttons body me the aur web par 44 high the (board 40). All set desktop par 560 chauda tha aur button ke upar line thi. Har text board se ~10% uncha tha (Flutter font ka Windows descent jod raha tha). Approval wait wale account ke liye realtime socket baar baar refuse hota tha aur browser me error aata tha.
- **Ab:** Teeno boards Done (390, 600, 768, 900, 1024, 1280, 1440 par check). Text ka default line height 1.26 = browser ka `normal`. Question ke neeche 10 px, caption 6 px (board ke negative margins, `Pull` widget). Toast dikh raha ho to sheet neeche 78 px jagah chhodti hai (board rule). "Profile complete" toast me star. Training experience / Where will you train ke tiles board jaise (dono line 11 px grey). Realtime sirf approved account ke liye, approve hote hi connect.
- **Kyun:** Gautam: Partial boards browser me check karke poore karo.
- **Updated:** app/lib/core/theme/text.dart, core/widgets/client.dart, core/widgets/overlays.dart, core/realtime/realtime.dart, app/services.dart, features/auth/auth_frame.dart, features/auth/setup/*, docs/screens/status.md, docs/phases/*

### 2026-10-15 · Auth — whole login flow (reset, invite, login link, verify, permissions)
- **Pehle:** "Forgot password?" ek chhota modal tha; email links (`/reset/…`, `/join/…`, `/verify`) "This page is on the way" dikhate the. Reset link 1 ghanta, verify 48 ghante chalta tha. Forgot page har email ke liye same jawab deta tha.
- **Ab:** Har link ka apna page board jaisa: `/forgot` + `/reset-password?token=` (ClientResetPassword), `/join/<code>` (ClientJoinLink), `/start?token=` login link, `/verify` + `/verify-email?token=` (ClientVerifyEmail), `/permissions` (ClientPermissions). Intro slides (ClientIntro) pehli baar phone par. Health step me health conditions + heart condition par doctor’s OK zaroori. Reset link 15 minute, verify 24 ghante (board ke hisaab se). Forgot page board ki tarah "No account uses this email" dikhata hai. Invite link batata hai kyun band hua (expired / off / full). Login link par "This is not me". Web app ab real paths use karta hai.
- **Kyun:** Gautam: login ka poora flow complete karo; har button / link / email ka page bana ho.
- **Updated:** app/lib/features/auth/*, app/lib/app/router.dart, backend accounts + clients, docs/screens/status.md, docs/rulebooks/flutter.md, docs/rulebooks/local-setup.md, README.md · Decision D-15

### 2026-10-15 · Process — whole flow and board status list
- **Pehle:** Screens flow ke first pages tak bante the; reset password page (email link wala) chhut gaya aur CURRENT.md me "Reset password" likha tha, jo done jaisa lagta tha.
- **Ab:** Flow tabhi done jab uske har button / link / email se khulne wala page bhi bana ho. Har board ka status `docs/screens/status.md` me; Done sirf browser check (phone + desktop) ke baad. Jo nahi bana, uska board naam likhna zaroori.
- **Kyun:** Gautam ne testing me pakda; aisi galti dobara na ho.
- **Updated:** docs/rulebooks/definition-of-done.md, docs/screens/status.md, CLAUDE.md, docs/memory/README.md, docs/phases/CURRENT.md

### 2026-10-14 · Docs — one file per topic
- **Pehle:** decisions, rulebooks, prd, phases ek-ek README me the.
- **Ab:** Har decision ki alag file (`decisions/0001-…`), har rulebook alag (`api, backend, flutter, git, local-setup, notifications`), PRD alag-alag (roles, auth, admin, trainer, client, notifications), phases alag files, aur architecture me poori API list + data model. `design-system.md` ka naam ab `design.md`.
- **Kyun:** Gautam: docs detail me aur alag files me chahiye.
- **Updated:** docs/*, CLAUDE.md

### 2026-10-14 · Fresh start — backend built, scope reset
- **Pehle:** Purane docs me SaaS / independent coaches, payouts, branches the.
- **Ab:** Scratch se build. Sirf ek gym (Admin = Vimal, Trainer, Client). Django backend poora bana (sab modules), offline-first client logging, realtime notifications, seeds aur tests. Neeche ke purane entries sirf history hain.
- **Kyun:** Gautam ka decision (2026-10-14).
- **Updated:** prd, architecture, decisions (D-01…D-13), rules, rulebooks, phases, memory, CLAUDE.md, README

### 2026-10-02 · Git — `develop` branch
- **Pehle:** Phase branches `main` se bante the aur `main` mein merge hote the.
- **Ab:** `develop` pe roz ka kaam. Phase branches `develop` se bante hain aur `develop` mein merge hote hain. Phase poora hone pe `develop` → `main` + tag.
- **Kyun:** `main` hamesha stable rahe.
- **Updated:** rules.md, runbook.md, git-commands.md, CLAUDE.md · D-29

### 2026-10-01 · Plans — Coach plan limits
- **Pehle:** Storage 5 / 25 / 100 GB + alag video quota; Starter aur Pro mein assistant coaches.
- **Ab:** Storage 5 / 10 / 50 GB (video included). Starter & Pro: 0 trainers, 1 branch. Studio: 5 trainers, 3 branches.
- **Kyun:** Clear, simple limits.
- **Updated:** CoachPlans, CoachPricing, CoachMyPlan, PRD · D-13

### 2026-10-01 · Coach billing — 3 models
- **Pehle:** Har coach pe sirf ek platform share %.
- **Ab:** Admin har coach ke liye chunta hai: revenue share only / plan only / plan + share.
- **Kyun:** Alag-alag coaches se alag deal.
- **Updated:** IndependentCoaches, CoachPlans, CoachMyPlan, CoachAccess · D-12

### 2026-10-01 · Payouts — Admin approval
- **Pehle:** Trainer payouts sirf "Due / Paid" dikhte the.
- **Ab:** Calculated → Pending approval → Approved → Paid (UTR ke saath). Kabhi automatic nahi. Coach apne trainers ke payouts khud approve karta hai.
- **Kyun:** Paise pe control.
- **Updated:** AdminPayments, TrainerDetail, CoachTeam · D-14

### 2026-10-01 · Branches — Ek trainer, ek branch
- **Pehle:** Trainer multiple branches mein ho sakta tha (primary + shifts).
- **Ab:** Ek trainer = ek branch. Admin "Move branch" se shift kar sakta hai.
- **Kyun:** Simple ownership, payouts aur schedule clear.
- **Updated:** AdminTrainers, TrainerDetail, BranchDetail, Branches, CoachTeam · D-11 · `decisions/0011-one-trainer-one-branch.md`

### 2026-10-01 · Search — Header search
- **Pehle:** Search field sidebar ke andar tha.
- **Ab:** Page header mein search icon → command palette (Ctrl+K).
- **Kyun:** User feedback.
- **Updated:** SearchPalette (44 web screens), WebSidebarNew · D-18

### 2026-09-30 · Roles — Cleanup
- **Pehle:** "Head coach" aur "Nutritionist" roles; Meera Shah coach bhi thi.
- **Ab:** Gym mein sirf Admin / Trainer / Client. Meera Shah = trainer. Independent coach = Ishita Verma Coaching.
- **Kyun:** Ek insaan do jagah same email/mobile se nahi.
- **Updated:** Kai screens (settings, permissions, coach screens, activity log) · D-08, D-10

### 2026-09-30 · Coach — Independent workspace
- **Pehle:** Coach workspace admin ke under, 70/30 split.
- **Ab:** Independent coach alag workspace; platform share admin set karta hai.
- **Kyun:** Model clear kiya ("coach ka hissa").
- **Updated:** Coach screens · D-09, D-27

### 2026-09-30 · Design — Cards & radius
- **Pehle:** Cards pe coloured left border, har jagah same radius.
- **Ab:** Koi left border nahi; radius hierarchy (4–6px sharp tak).
- **Kyun:** Design quality.
- **Updated:** design.md, kai screens · D-19

### 2026-09-30 · Web sidebar — Naya design
- **Pehle:** Search field, neeche profile naam, active item pe left border.
- **Ab:** Pin / collapse / rail, active item filled pill, profile block nahi.
- **Kyun:** User feedback.
- **Updated:** WebSidebarNew (saari web screens) · D-18

### 2026-09-30 · Login — Register link hataya
- **Pehle:** Login pe "invite nahi hai → register" link.
- **Ab:** Register sirf invite link se.
- **Kyun:** Controlled access.
- **Updated:** Login, LoginWeb · D-06

### 2026-09-30 · Notifications — View all
- **Pehle:** Bell panel ka "View all activity" → Activity log.
- **Ab:** "View all notifications" → date-wise Notifications page.
- **Kyun:** Activity aur notifications alag cheezein hain.
- **Updated:** NotificationPanelWeb, NotificationsWeb

### 2026-09-29 · Design — Theme toggle
- **Pehle:** Theme toggle sirf sidebar badalta tha.
- **Ab:** Poori screen ka theme badalta hai.
- **Kyun:** Bug / UX.
- **Updated:** Saari screens

### 2026-09-29 · Design — Illustrations
- **Pehle:** Khud draw kiye illustrations.
- **Ab:** unDraw illustrations (recoloured).
- **Kyun:** Professional look.
- **Updated:** Illus wali screens, design.md · D-20

### 2026-09-29 · Product — Solo mode hataya
- **Pehle:** Client khud apna plan chala sakta tha (solo mode).
- **Ab:** Har client admin/trainer ya independent coach ke under.
- **Kyun:** Business model.
- **Updated:** PRD · D-04

### 2026-10-13 · Design system — Sidebar aur Toast add kiye
- **Pehle:** Design system board (canvas page `system`, `Main.dc.html`) me Colours, Type, Radius, Buttons, Inputs, Tabs, Filter/dropdown/3-dot, Badges, Breadcrumbs, Stats cards, Data table, Page header, Profile button aur Modal the. **Sidebar aur Toast miss the** — har screen pe use hote hain par kahin documented nahi the.
- **Ab:** Board pe do nayi sections hain, dono live rendered:
  - **Sidebar** — open (240) aur mini (68) dono rails, plus ek "Rules" card (admin order, trainer list, phone bottom bar, "Never" rules).
  - **Toast** — `pg-toast` (admin/trainer, 3 examples) aur `ca-toast` (client app, 6 kinds: ok / info / warn / err / del / star).
- **Kyun:** Gautam ne bola — dono design system me hone chahiye taaki Flutter me ek baar banake reuse ho.
- **Updated:** canvas `Main.dc.html` (v275, board height 4335 → 5900), `canvas.json`, `docs/design.md` (Sidebar aur Toast ka poora spec), `docs/screens/behaviour.md` (§1 aur §6.5)

### 2026-10-13 · Docs — behaviour.md (har screen, har button)
- **Pehle:** Screens ka record sirf `docs/screens/use-cases.md` me tha, jo **purane** repo boards (118 artboards, Community/Coach workspace/website wale parked screens ke saath) se bana tha. Live canvas se match nahi karta tha, aur usme "button click pe kya hota hai" nahi tha.
- **Ab:** Naya file **`docs/screens/behaviour.md`** — live canvas ke 102 boards se banaya. Har screen ka ek section: kya hai → har control ka `| Control | Click pe |` table → modals / drawers / sheets aur unke saare fields aur options → mock data. 6 areas: Shell, Admin (25), Trainer (7), Client app (12), Login/join/onboarding (7), Common patterns.
- **Kyun:** Flutter build karte waqt har screen ka behaviour ek jagah chahiye tha. Clash hone pe **behaviour.md jeetti hai**, `use-cases.md` nahi.
- **Updated:** naya `docs/screens/behaviour.md`; `use-cases.md` ko purana mark kiya (behaviour.md ke intro me)

### 2026-10-13 · Design system — Toast ka size aur radius ek jaisa
- **Pehle:** Admin/trainer toast (`.pg-toast`) 380 wide / min 320, radius 12, padding 10. Client app toast (`.ca-toast`) 366 wide (phone pe left/right 12 pe edge-to-edge), radius 8, padding 12. Do alag-alag box.
- **Ab:** Dono ka **width 360** (`max-width: calc(100% - 24px)`), **height ~49**, **radius 14**, padding `8px 10px 8px 16px`. Sirf fill alag — admin dark `#1F1F1F`, client me 6 colour kinds.
- **Kyun:** Gautam ne canvas pe comment kiya — height thodi kam, thoda zyada rounded, aur "ye wale toast ki style lo sabhi me: width, height aur radius".
- **Updated:** canvas `twv.css` + `Main.dc.html` captions (v276), `docs/design.md`, `docs/screens/behaviour.md` §6.5

### 2026-10-13 · Design system — Toast ki jagah ab dynamic
- **Pehle:** Har board apna bottom hardcode karta tha. Client phone boards 82, admin web 24, kuch phone boards 92/96. Nateeja: `ActivityMobile`, `AdminDashboardMobile`, `ClientsMobile`, `ApprovalsMobile`, `CalendarMobile`, `TrainerMoreMobile`, `AdminMoreMobile` pe toast 24 pe tha — **bottom nav ke upar chipka hua**. Aur login/welcome/join/verify/reset/permissions wale phone boards pe toast **top 40** pe aa raha tha, bottom pe nahi. Bottom sheet khulne pe toast sheet ke beech me aa jata tha.
- **Ab:** Ek variable `--toast-b` sab decide karta hai: bar nahi to **20**, bar hai to **83** (bar 71 + 12 gap), sheet khuli to wapas **20** aur sheet ke upar float. Sheet apna `padding-bottom` **78** kar leti hai taaki uske buttons na dhakein. `:root:has(.ca-tabs)` / `:has(.mb-nav)` / `:has(.ca-back)` se — ek board = ek screen, to CSS khud dekh leta hai.
- **Kyun:** Gautam: *"toast appears correct dynamically at bottom… agar bottom navbar hai to uske thoda sa uper hi… and bottom sheet ho to ache se aae."*
- **Updated:** canvas `twv.css` + `Main.dc.html` captions (v278), `docs/design.md` (placement table), `docs/screens/behaviour.md` §6.5

## 2026-10-14 · Flutter foundation done
- App entry (`main.dart`, `app/app.dart`), go_router with role redirect and one shell route.
- Shared widgets, API client, offline outbox, read cache, realtime socket, session.
- Font + logo declared in `pubspec.yaml`. Analyzer clean, web build compiles.

## 2026-10-14 · Login and setup backend
- Setup steps follow the client boards (goal, about, schedule, health, food); staff checklist filled from them (D-14).
- New goal `event` (Event prep). Migration `clients/0002`.
- "Finish setup later?" reminder choice (Tonight / Tomorrow / In 3 days / Off).
- Login: 5 wrong tries → 15 minute lock; error code `invalid_login` with `tries_left`, then `locked`.
- Errors now carry our own code (e.g. `invalid_login`, `locked`) instead of always `validation_error`.
- `user.client` in login and `auth/me/`: setup progress and coach name.
- `gym/` is public (help sheet on the login screen).

## 2026-10-14 · Login and setup screens (Flutter)
- Welcome, Log in, Need help, Reset password, Terms, Approval wait, 5 setup steps, Finish later, Checklist, All set.
- Client components in `core/widgets/client.dart`. "Keep me logged in" off keeps tokens in memory only.
- Seed: pending sign-ups (Neha, Karan) and a client with setup to do (Isha).
- `user.client.setup_later` so log in skips the setup steps after "Save & leave".
