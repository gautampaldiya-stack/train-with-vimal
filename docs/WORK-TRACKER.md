# Work tracker — kitna hua, kitna baki

Probid ki poori list ek jagah. **Last updated: 2026-12-19** · branch `working`.
Isko har kaam ke saath update karo: kaam khatam hone par item **Remaining se Completed me** le jao
(ya uska mark ✅ karo) aur `changes.md` / `phases/CURRENT.md` me bhi likho.

Sahi context ke liye: [HANDOFF.md](HANDOFF.md) · [phases/CURRENT.md](phases/CURRENT.md) · [changes.md](changes.md) · [screens/status.md](screens/status.md)

## Mark ka matlab
| Mark | Matlab |
|---|---|
| ✅ | Ho gaya (code `working` par) |
| 🔧 | Abhi chal raha hai (kisi thread me coding ho rahi hai) |
| ◐ | Aadha ho gaya, baaki likha hai |
| ⬜ | Shuru nahi hua (code me nahi mila) |
| ❓ | Probid ka jawab chahiye |

Numbering Probid ki list jaisi hi hai (A–M ke item 1–80 ek chain me; N–S ke item 1 se).

## Ek nazar me (2026-11-02)
| Hissa | Total | ✅ | 🔧 | ◐ | ⬜ |
|---|---|---|---|---|---|
| Completed (1–11) | 11 | 11 | 0 | 0 | 0 |
| Remaining A–M (1–80) | 80 | 0 | 2 | 7 | 71 |
| N Package (1–9) | 9 | 0 | 0 | 0 | 9 |
| O Custom notification (1–4) | 4 | 4 | 0 | 0 | 0 |
| P Circuit (1–7) | 7 | 7 | 0 | 0 | 0 |
| Q Workout plan weeks/swap/copy (1–5) | 5 | 5 | 0 | 0 | 0 |
| R Check-in builder (1–9) | 9 | 7 | 0 | 1 | 1 |
| S Nutrition additions (1–3) | 3 | 3 | 0 | 0 | 0 |

(Item 12 of Completed khali tha; neeche "Incomplete notes" dekho.)

## Abhi chal raha hai (thread "Fix push notifications on mobile", 2 Nov)
Is thread me Probid ki 31 Oct wali list ka kaam chal raha hai:
- ✅ Food list crash (`Null is not a subtype of num`) fix — commit `04f8c8c`
- ✅ Swap ke baad Planned = coach ka portion, Set to default wahi — commit `491587e` (S1)
- ✅ Log something else (off-plan): ek-line rows, Ate it, Edit portion — commit `4095a7d` (S2, A5 ka hissa)
- ✅ Meal photos: pehle 4 tak photos (har ek remove), phir ek Mark as eaten (S3) — push ho gaya
- ◐ Check-in form builder — commit `4a78061`: number stepper ke beech type box, weekly me "Other" text field, admin Body measurements question (measurements chunna), photo "No photos this week" toggle, admin ke suggestion chips, koi auto-added question nahi (purane forms ke liye migration). Weight quick pick: Weight-tag wale number question par apne aap. Baaki R3–R8 settings neeche likhi hain.

- ✅ Toast ki jagah (2 Nov, screenshots): workout logger me toast mini bar se 10 upar (pehle tab bar ka 75 bhi juda tha, isliye bahut upar). Bottom sheet khuli ho to toast sheet ke theek upar, screen ke top par nahi (sheet bahut lambi ho tabhi top).
- ✅ Form builder "New question" modal: Cancel / Add question footer me fixed, modal 680 wide (2 Nov).
- ✅ Check-in builder ki baaki R settings (R3–R8), Probid OK 2 Nov. Sirf choice option ka icon baaki (R5).

## 3 Nov
- ✅ Scrollbar: patla, gol thumb, grey track nahi; list ke apne right gutter me (food list, past check-ins), rows / + buttons ke upar nahi.
- ✅ Log food list card: header (All foods / Recent / My foods + count), sab rows ek height, card ke kinare tak scroll.
- ✅ Meal photos: card ke header se photo hataya (neeche photo bar me hai), har photo par "+1" badge hataya.
- ✅ Swap sheet: planned food coach ki unit me ("1 cup"), pehle grams se pehli fit unit ("8 tbsp") ban jaati thi.
- ✅ Log food "Add to Snack" error (3 Nov, screenshot): Snack 4:30 pm se pehle band tha, app generic "highlighted fields" dikhata tha. Ab band meal kabhi default target nahi banta, Add par "Snack opens at 4:30 pm" aata hai aur chune foods bache rehte hain; har error toast me server ka asli reason. *(commit `5d7c57a`)*

### 3 Nov feedback (phone screenshot, 12:52)
- ✅ Water card: "Log water" button normal size (poori width nahi).
- ✅ Meal photos: koi bhi photo kholo to wahin se next / previous (swipe + teer), card, preview, photo bar aur "Did you eat" me.
- ✅ Today's calories sheet: Eaten / Left / Still ahead / Target / Protein / Carbs / Fat, ek row me 2, koi box nahi, beech me patli vertical line aur rows ke beech line; har value ke saath ek line ka matlab.
- ✅ This week card: chune din ki line ek hi line me (wrap/overflow nahi, chhoti ho jaati hai); neeche "This week" bold ke saath avg.
- ✅ Toast + bottom sheet: toast sheet ke asli top (screen par jahan sheet hai) ke theek upar, sheet ke title/buttons par nahi.
- ✅ Kal ka meal: aaj jaise saare options (photo ke saath Mark as eaten, Edit portions, meal menu, Log something different / Ate something else kal ke din me).
- ✅ Off-plan food add karte hi Eaten (Probid ne chuna 3 Nov): pending / "Ate it" / "Not logged yet" hata diya (migration 0011 field hatata hai).
- ✅ Water bhi meals jaisa: sirf aaj aur kal log hota hai, baaki din sirf dekhne ke liye (app + server).
- ✅ Week card ka naam chune din ke hafte se: "This week" / "Last week" / "Week of 19 Oct"; neeche avg wali line me bhi wahi naam.
- ✅ Today's calories ring me rang: plan ka khana neela, off-plan amber (pehle sirf ek rang).

- ✅ Mark as eaten (phone): sheet me meal ka naam, kitne foods aur kcal, phir 2 saaf options (photo ke saath / bina photo, har ek ki line). "Did you eat this?" me har group apne rang me (Will be logged neela, Already logged hara, Added outside the plan amber), bold heading + kcal, neeche bold Meal total.
- ✅ App icon: safed background par TWV logo (neela gola), pehle poora neela tha (Android adaptive icon regenerate).

- ✅ Edit portions (logged meal): sheet seedha khulti hai; "Change what is logged?" sirf Save par aur tabhi jab kuch badla ho (pehle kholte hi poochta tha).

- ✅ Water card: 3-dot ki jagah History (ghadi) icon, tap = seedha History. History: upar is hafte ka saar (avg/din, goal days, kul), phir har hafta alag card me (naam + tareekh), har din ka bar, upar litre, target pe hara, aaj ka din neela.

- ✅ "Did you eat this?": har food ke neeche protein · carbs · fat, aur Meal total (hamesha) me kcal ke saath kul protein · carbs · fat.

- ✅ Today's calories sheet me halka rang: har value ke aage rang ka dot (ring/bars jaisa), Eaten neela, Left hara (Over amber), Eaten aur Protein/Carbs/Fat ke neeche patla rangeen bar.

- ✅ "Preview this meal" behtar: upar bada kcal (plan se +/-), Protein · Carbs · Fat dividers ke saath; phir rangeen groups (Eaten from your plan hara, Skipped grey, Added outside the plan amber) har food ke macros ke saath; photos; Edit portion kal ke meal par bhi.

- ✅ "Swapped from …" ab apni alag line me (meal card aur preview), Edited badge ke paas kat ke "…" nahi hota.

- ✅ Ek tap = ek kaam (poore app me): koi bhi sheet, modal, menu ya photo viewer 2 baar tap par 2 baar nahi khulta; buttons aur icon buttons double tap par ek hi baar chalte hain. Steppers (+/−) pehle jaise baar baar chalte hain. Rule docs/rules me.

- ✅ Log food: logged meal (jaise Breakfast) me food add karne se pehle confirm "Breakfast is already logged — Add 2 foods to it? +268 kcal" (Other time par nahi).

- ✅ Log food: search ke neeche "Try: paneer · dal · roti · rajma" chips hata diye.
- ✅ Log food: Create custom food save karne par crash ("TextEditingController used after being disposed") fix; sheet poori band hone ke baad hi fields free hote hain.
- ✅ "Preview this meal": har food ka kcal ab ek seedh me right side (pehle har row me alag jagah).
- ✅ Water history naya design: upar halka blue summary (avg a day / X of Y days on target / this week); har hafta bina grey card ke, patle gol bars (blue, target par green), dotted target line, value sirf jis din paani piya, aaj ka din highlight; header "This week · 2–8 Nov" + "avg 1.75 L · 0 of 2 days"; purane hafte band, tap karke khulte; neeche key (3 L target / below target / target reached).
- ✅ Home water card ab Food page wala hi card hai (ek shared `WaterCard`): litres, glass bar, History icon, "Log water" → wahi sheet (din ka total ml). Water habit na ho to "not assigned".
- ✅ Habits & supplements page: water "Log water" sheet (sirf aaj/kal), steps/sleep me number tap karke type, tick habit aur supplement (Take / Undo / Took it) par Yes/No confirm — Home jaisa.
- ✅ Habits page cards (Day): ek chhoti line jo phone par poori dikhe (goal, ya progress; tick habit "Yes / no · tick it when done"), sab buttons ek jaise outline, "No streak yet" grey. Week: upar 2 tiles me rangeen % + "X of Y" + patla bar, best streak alag line.
- ✅ Water history (2nd round): upar Today / Yesterday tiles (litres / target, bar, tick), chaude bars (column ka ~60%), sirf This week khula, baaki hafte band par har din ka dot + total + avg + days; web par sheet chaudi (560).
- ✅ Home (phone) status bar: scroll karke blue hero upar chala jaaye to status bar ke peeche page ka rang aur kaale icon (pehle safed icon safed cards par gayab). Trainer Dashboard par bhi same (`HeroStatus`).
- ✅ Home workout card: "See all" (aur "+ N more · See all") Train page kholta hai, usi din par (`/train?date=`).
- ✅ Other time sheet: "Now" / "30 min ago" tap ke waqt ki ghadi lete hain (sheet kab khuli usse nahi).
- ✅ Other time sheet: "Use this time" sirf tab chalta hai jab time poora aur sahi ho (ghanta 1–12, minute 00–59, aage ka nahi); warna button off.

Rule (Probid 3 Nov): aise chhote naye changes bhi yahan likhne hain, chahe REMAINING list me na hon.

Probid ka rule (2 Nov): abhi screenshot nahi lena, mobile par try nahi karna. Sirf code, `flutter analyze` aur backend tests; test Probid karenge.

## Decisions (confirmed)
- **Cardio:** KM poora hata do. Sirf BPM. KM ka migration nahi chahiye.
- **Rest timers:** Admin lock/set kar sakta hai. Client workout ke dauran badal sakta hai. Admin ko planned rest vs actual rest dikhna chahiye.
- **Water target:** Sirf admin set karega. Client edit nahi kar sakta.

---

## ✅ COMPLETED

1. **Media / Onboarding images:** onboarding preview (Finish se pehle) me images nahi dikh rahi thi. `.env` variable add karke fix. *(Phase 2, commit `08dc22a`)*
2. **Nutrition (Train): food aur photos**
   * Har food skip ho sakta hai, uska portion edit ho sakta hai.
   * "Ate it" option food ko eaten mark karta hai.
   * Ek meal me kai photos. Photo select karne par photo card add hota hai, thumbnails upar dikhte hain. Thumbnail tap = preview. *(Phase 3, `d25ced6`)*
3. **Nutrition (Train): confirmations** — meal log karna, single food par "Ate it", meal unlog karna. *(`d25ced6`, `28e54a1`)*
4. **Nutrition (Train): "Daily target" hata diya.** Today's card me planned food vs consumed dikhta hai. *(`28e54a1`, D-86)*
5. **Nutrition (Train): meal timing**
   * Upcoming meal abhi log nahi hota. Meal time se 30 min pehle khulta hai.
   * Meal unlog ho sakta hai.
   * Meal ka time aane se pehle edit nahi hota. *(`28e54a1`, D-86)*
6. **Log Food page**
   * Food tap karke portion set, phir select.
   * Neeche button "Add n food to {meal}".
   * Unsaved changes ke saath bahar jaane par poochta hai: meal me add ya discard.
7. **Home:** cards rearrange (drag & drop), remove aur add. *(Phase 6, `9f2761d`, D-87)*
8. **Home:** "Daily Check-ins" card quick fill ke liye. *(`9f2761d`)*
9. **Home:** "Progress" card (weight, body fat, muscle, strength) aur "Weekly Adherence" card. *(`9f2761d`, `89658d4`)*
10. **Mobile navigation**
    * Main tabs (Train, Food, Progress, More) par back se app band nahi hota. "Do you want to exit?" poochta hai.
    * Baaki pages back par Home jaate hain.
    * Main tabs par status bar (time, battery, network) ab saaf dikhta hai. *(Phase 4 `d5df1ba`, Phase 5 `d0d47d1`)*
11. **Train page:** week strip me sirf date (day name hata). Bodyweight aur kg tabs hata diye. Existing toggle rakha. *(`9f2761d`)* — dhyaan: neeche "Incomplete notes" me day name wala sawal.

---

## 🔧 REMAINING

### A. Nutrition (Train page) — ✅ sab ho gaya (3 Nov), Probid ka test baaki

1. ✅ Bottom navbar tab hidden rahe jab koi bhi bottom sheet khula ho.
2. ✅ Today's calories sheet: Left / Still ahead ek hi tarah round (1958 = 1958), har line ka matlab sheet me likha, "Got it" hataya, target coach ka.
3. ✅ Edit portion (meal level): decimal type karte hi save (pehle sirf blur par), photo delete par "Delete this image?", logged meal ki photos foods ke neeche (thumbnails + count, tap = view), log ke baad change/remove options gayab.
4. ✅ Ek food ya poora meal skip karne par confirmation.
5. ✅ Off-plan (bahar ka) food
   * ✅ Today's calories card me rangeen bar: Plan, Off-plan, Skipped.
   * ✅ Off-plan foods meal me normal foods jaise, "Off-plan" tag ke saath.
   * ✅ Off-plan portion edit aur entry delete.
   * ✅ Badla (3 Nov, Probid): Log Food se add kiya food turant Eaten aur gina jaata hai (client wahi add karti hai jo kha chuki). Pehle wala "pending / Ate it" hata diya.
   * ✅ Meal card: extra foods ka +kcal sirf gine hue foods ka.
6. ✅ Mark as eaten confirmation: Will be logged / Already logged / Added outside the plan, aur photos.
7. ✅ Logged meal preview: "Preview this meal" (Logged · Undo ke saath), foods tap nahi hote, preview me foods, totals, photos, "Edit portion" → sheet me "Edit & Log" aur "Cancel".
8. ✅ Yesterday logging: week strip me pichhla hafta (swipe), Monday ko last Sat-Sun dikhte hain. Kal ka chhoota meal "Log this meal for yesterday". Usse purane din sirf dekh sakte hain.
9. ✅ "This week" card: Monday ko last Sat-Sun bhi (halke), average sirf is hafte ka, chune din par kcal, protein aur meals logged.
10. ✅ Water card: water habit nahi to "Water habit is not assigned to you yet" (log bhi nahi hota). "Log water" button → sheet (− / ml / +, value tap karke type). 3-dot → History (is hafta + pichhle 3). Us din ka water saaf, target coach ka (habit target, warna plan), client edit nahi karta.


#### A · 4 Nov: koi meal plan nahi (Probid)
A11. ✅ "No meal plan yet" card se Log food button hatao.
A12. ✅ Log Food page bina plan: meal chips (Add to snack…) disabled; sirf foods dekh sakte aur apna custom food bana sakte, meal me add nahi.
A13. ✅ Other time sheet na khule: "Your plan is not created yet. You can use this after it is created."
A14. ✅ Quick add bhi disabled.
A15. ✅ Home bina plan: har din "Rest and recover" nahi, "Plan not assigned yet".

A16. ✅ Food Log tab: "Copy yesterday" sirf jab kal kuch log hua ho (warna "Nothing was logged yesterday…"); paas wala Log food button hataya.
A17. ✅ My foods: apne food par long press (web: right-click) → Delete? confirm → My foods / search se hatta, Undo; jis din log hua wo din waisa hi (entry ki apni copy).
A18. ✅ Plan builder: library se delete hua food plan me "· Deleted from Foods" (laal) dikhata hai; aisa plan save bhi hota hai (pehle deleted food wala plan save par error deta).
A19. ✅ Log water sheet: upar L / ml switch; L me 0.25 L ke step, ml me 250 ml; server par ml hi jaata hai. Aakhri chuna unit yaad rehta hai (app khula rehne tak).
A20. ✅ Water history: khula week alag dikhta hai: halka neela panel + border, chevron ghoomta hai, bars ke peeche halka neela track, target line upar; band weeks alag white boxes.

### B. Log Food page — ✅ sab ho gaya (3 Nov), Probid ka test baaki

11. ✅ "Other" time sheet: stepper hata diya. Ghanta (1–12) : minute (00–59) ke 2 box, AM/PM switch; galat number par laal line, aage ka time ho to "Use this time" nahi chalta. Now / 30 min ago chips rakhe.
12. ✅ Create custom food: Cancel/Save par error. Wajah: sheet ke text box sheet band hote hi dispose ho jaate the, jabki band hone ka animation chal raha hota tha. Ab sheet apne box khud rakhti hai (`showAppSheet(owns: …)`) aur sheet poori hatne ke baad hi free karti hai. Other time sheet bhi isi tarah. Widget test `test/food_sheets_test.dart`.
13. ✅ Food list UI: list aur upar ki added-food list behtar karo. Saare items same height, theek se arranged. Back-press confirmation me buttons chhote. *(crash fix `04f8c8c`; 3 Nov: list card header, same-height rows, scrollbar ✅; upar ki added-food list ✅: har row same height, naam + amount/protein, kcal right side ek column me, chhota remove button, group heading me ginti aur kcal; back-press confirm ke buttons chhote ✅)*

### C. Home page — ✅ sab ho gaya (3 Nov), Probid ka test baaki

14. ✅ Weekly Adherence: pehle sirf daily check-in ginta tha (Mon→aaj). Probid ne option 1 chuna (3 Nov): Mon se ab tak workouts + meals + daily check-in + habits, jo plan tha usme se kitna hua, sab barabar weight. Aaj sirf jo due ho chuka (meal ka time nikal gaya) ya ho gaya. Card me bada %, "X of Y done so far" aur 4 lines (Workouts / Meals / Check-ins / Habits). Coach ka adherence bhi isi rule se (pichhle 7 poore din). `metrics.plan_adherence`, test `tests/test_plan_adherence.py`.
15. ✅ Habits card (Water habit → "Log water" = Food jaisi sheet, total ml type bhi; Steps/counter aur Sleep me number tap karke type, sleep "7:30" / "7.5"; tick habit par Yes/No confirm dono taraf)
    * Habits se logging: har habit ke liye bottom sheet.
    * Water ke liye Nutrition water card jaisi hi sheet.
    * Sleep aur Steps sheets: stepper value tap karke editable text field (manual entry).
    * Tick habits par Yes/No confirmation.
16. ✅ Supplements: Take aur Taken (undo) dono par Yes/No confirm.
17. ✅ Food card (Ate it → `/food?meal=<id>`, Food page us meal par scroll + thodi der ring; Up next: time/opens chip, naam, kcal, foods, macros, aaj ke meals ke dots "2 of 4 logged"; header me Log food ki jagah See all)
    * "Ate it" tap = Nutrition page khule aur relevant meal par scroll kare (jaise snack time par Snack card).
    * "Up next" section behtar karo.
    * "Log food" button hatao.
18. ✅ Workout card: pehle 3 exercises numbered card par hi (naam + sets line), "+ N more · See all", shuru hua workout ho to "X of N exercises" bar aur ho chuke par hara tick; future din ka alag See all button hata diya.

#### C · 4 Nov
C20. ✅ Edit home: kisi bhi Home card par long press → bottom tabs ki jagah bar "Edit home?" Cancel / Edit home (halki vibration). Phone ka back bar band karta hai. Web: long press ya right-click se seedha Edit home. Home ke neeche wala "Edit home" button hata diya.
C21. ✅ Home Check-ins card: text left, button / Done / date chip right.

C22. ✅ Long press card: long press poora hone par vibrate, aur usi waqt neeche "Edit home?" bar slide hoke upar aata hai + card ka chhota bounce; normal tap / scroll par card nahi hilta.
C23. ✅ Habits aur Coming up bhi Home layout cards: Edit home me move / remove / Add card. Coming up ka naya card (header + rows, khaali ho to line). Purane saved layouts me dono end me jode (migration clients 0009).
C24. ✅ Workout card header ka rang rounded corners se bahar nahi (border upar draw).
C25. ✅ Weekly adherence: kuch planned nahi to empty line; 0/0 wale parts nahi dikhte.
C26. ✅ Home Check-ins card: baaki cards jaisa header (icon, "Check-ins", subtitle "2 to fill · Aman reads them" / "All done for now").
C27. ✅ Supplements card bhi Home layout card: move / remove / Add card (migration clients 0010 saved layouts me jodti hai).
C28. ✅ Home Food card "Up next": aaj ka pehla meal jo log / skip nahi hua; meal log ya skip hote hi agla meal. Koi har-minute check nahi (Probid). App wapas kholne par din reload.
C29. ✅ Coming up card: Probid ne kaha jaisa hai theek hai (koi badlaav nahi).
C30. ✅ Client pages ka header scroll nahi hota: title (aur back) upar fixed, sirf content scroll. Check-ins, Progress (+ History / Photos / Compare), Food, Log food, Train, Workout, Habits, Library, More (+ Profile), About. Home ka blue hero waisa hi.

### D. Progress / More / Notifications

19. ✅ Progress: Workouts stat card (Waist aur Bench best ke beech) samajh nahi aata. Meaningful details dikhao. → Har tile me value + ek line: Waist "−X cm since start" (kam hua to hara), Workouts done "This week X of Y", Bench best "Heaviest set so far".
20. ✅ More, Account section: "Notifications" aur "Notification settings" hatao (bell already notifications kholta hai). Client ke liye "Unit & Preferences" ki zaroorat nahi. → Ab sirf Privacy & data, My activity (phone), Help & about. Notification settings Notifications page ke gear se.
21. ✅ Notifications page: delete notification option hatao. → Notification sheet me sirf "Mark as unread" aur link button.
22. ✅ More, Trainer details sheet: trainer photo left, details right, extra details neeche. → Title "Your trainer"; left 84 px photo (na ho to initials), right naam, "Your trainer since", program, speciality chips; neeche About, Works best with, Experience/Languages/social (sirf jo trainer ne 'What clients see' me on kiya), Certificates, phir Your plan rows. Backend account coach payload me photo + public card. Round 2 (Probid: ache se arrange karo, design normal): upar grey header box (photo 76 px left; naam, since, "X yrs experience · languages", speciality chips right), phir alag white sections About (about + Works best with), Your plan, Certificates (tick ke saath), Contact (mobile/email/social). Har section me label left, value right, same spacing.

#### D · 4 Nov
D23. ✅ Progress Weight card (khaali): "Log weight" chhota button, right side.
D24. ✅ History: "No logs in this range" par "Try 3 months" button hataya (sirf "Show all types" jab type chuna ho).
D25. ✅ Progress Adherence card: Home jaisa hisaab (workouts, meals, check-ins, habits). Bars sirf plan shuru hone wale week se (max 8); plan nahi to sirf "Shows once … assigns your plan". Bar tap → neeche us week ka box: dates, %, "x of y done", har part ki line. Header me overall %.
E52. ✅ Check-ins page upar ke numbers Goal weight card jaisa: "Your check-ins" + streak pill, teen cells (label, number, line), streak highlight.

### E. Check-ins (Client)

23. ✅ Check-in page cards *(3 Nov)*
    * Daily card par sawal ki list nahi: "6 questions from Aman · takes about 30 seconds".
    * Weekly: due din aur time client ke weekly schedule se (Client profile → Send a form → When, "Every week"; warna Sunday 6 pm). Usi din se khulta hai aur 2 din aur khula rehta hai; pehle din se pehle button locked ("Opens Sun"). Due din par "Due today", baad me "Still open".
    * Reminder 10 am, 2 pm, 7 pm har khule din par (jab tak na bhara). 3 din baad Missed, agla dikhta hai.
    * ✅ Admin ka description card par (4 Nov): form builder → Form details me "Description (optional)" box (admin + trainer, daily / weekly / sab forms). Client ke Daily / Weekly card par aur form ke upar dikhta hai; khaali ho to kuch nahi. Client copy aur Duplicate me saath jaata hai. Migration checkins 0010.
24. ✅ Past Check-ins: scrollbar hata (fade + "Scroll for older" bache). Detail sheet: upar numbers (sirf jo hain), coach reply, phir "Your answers" box me har sawal (form ke shabd) left, jawab right; photos neeche.
25. ✅ Questions: sirf admin ke sawal. Daily ka "Anything else?" note card aur water/steps line hata. Har type ka sahi input (number box ya − / +, single/multiple/dropdown/yes-no with Other, scale, short/long with coach chips). Photo aur body measurements sirf weekly me.
26. ✅ Header: phone par "Week 3 of 12 · Aman reads every one" (program ka naam sirf web par).
27. ✅ Daily check-in card *(Probid 3 Nov: aaj ke din ka, agle din bhi khula, Food jaisa)*
    * Check-in usi din ka hai; agle din raat tak bhi bhar sakte hain. Card: "Yesterday, Mon 2 Nov · open until tonight", "Log yesterday's data (Mon, 2 Nov)…", button "Fill yesterday's check-in". Home card bhi.
    * Server: daily sirf aaj ya kal ki date. 2 din purana Missed.
28. ✅ Weekly check-in card: chips hataye ("6 questions · takes about 2 minutes"); next due date schedule se; sirf khule din par enabled.
29. ✅ Measurement logs
    * Weight, measurements aur photos weekly check-in ke din due (schedule wala din).
    * Progress → Log measurements me naam tap = us measurement ki history sheet (date, value, pichle se change).
    * Stepper hata, plain number box (khali = is baar nahi napa). Weekly check-in ke measurements me bhi.
30. ✅ Daily check-in bugs *(root causes)*
    * ✅ Other: daily me ab weekly wala same choice widget (`CkChoice`), Other + text box. Coach forms me bhi.
    * ✅ Duplicate questions: do published daily forms ho to app `-updated_at` se form uthata tha, builder ka draft autosave bhi `updated_at` badalta tha, isliye form badal jaata tha. Ab `library.live_form()` = sabse naya banaya published form. Daily ka hard-coded "Anything else?" bhi hata. Test.
    * ✅ Submit error: daily multiple choice ko text box se bhejta tha ("Pick one of the options"), number − / + 0 se shuru hota tha (min se kam), photo/measures ka galat jawab. Sab theek; error toast ab sawal ka naam aur server ka reason dikhata hai. Test.
    * ✅ Daily na dikhna: wahi form swap (archived/badla form). Ab ek tay rule.
31. ✅ Partially completed onboarding (4 Nov): ginti `onboarding.status()` se (Home row aur Check-ins card same number). Card se /setup pehle adhoore step par khulta hai; step 0 par Back = Home (approved client). "Finish later" sheet: "You have completed 4 of 12 questions…", buttons Continue / Save, do it later.
32. ✅ Unsaved check-in exit: weekly ya daily me jawab badle aur bheja nahi, back par "You have not finished this check-in" · "Save and continue later" / "Discard". Daily ka draft bhi phone par (aaj tak).
33. ✅ Finish (sent) page: hara header (tick, title, kab), "Your answers" box me har sawal number ke saath, sawal grey, jawab bold neeche; khali = "Skipped"; photos alag box.
34. ✅ Sub-pages ka back button: box hata, plain ← arrow (`CaBackBtn`), har client sub-page aur setup pages par ek hi widget.


#### E · 4 Nov (Probid, phone screenshot)
E35. ✅ Home Check-ins card: 3 rows, Onboarding (sirf adhoora ho to, "4 of 12 filled", Fill now / Continue), Daily (Fill now), Weekly (Fill now sirf due din, baaki din next due date). Done ho to done state, button nahi.
E36. ✅ Check-ins page week strip (Food jaisa): din chuno = us din ka daily check-in. Done: daily card me 14 din ka strip (pichla + ye week), sent par tick; din chuno to `me/checkins/?day=`.
E37. ✅ Edit rule Food jaisa: sirf kal (aur aaj) bhar/badal sakte; purane din sirf dekh sakte. Done: server aaj/kal ka daily hi lene/badalne deta hai; purane din "Missed" ya sirf View, Edit button nahi.
E38. ✅ Past weeks preview: kisi bhi purane week ka weekly check-in kholo, saaf sawal-jawab. Is week ka bhar ne ke baad bhi preview. Done: past list ka har row sheet me Q&A kholta hai; is week ka "View what you sent".
E39. ✅ Daily streak / stat cards: sab blocks ki height barabar.
E40. ✅ "Anything else?" hard-coded hatao (E25 me hua; build check karna), sirf admin ke sawal.
E41. ✅ Har sawal ka "Description / subtitle" field admin builder me (weekly, daily, onboarding); client ko wahi dikhe, hamara likha nahi. Done: "Help text" field pehle se tha, naam "Description / subtitle"; daily page par bhi dikhta hai, app ka likha fallback hata.
E42. ✅ Bug: phone par adhoora onboarding ("fill the remaining") Check-ins page par nahi dikhta. Root cause + test. Root cause: Check-ins/Home par onboarding ka koi card hi nahi tha. Ab Check-ins par Onboarding card, Home par row (0 jawab aur naye approve hue client ke liye bhi). Test: tests/test_onboarding_pending.py.
E43. ✅ Bug (web): onboarding par "Finish and leave" (0 jawab) + "remind me tomorrow", agle din na reminder na pending onboarding. Reminder ki date/timezone, job chalta hai ya nahi, 0 jawab par card chhupta hai ya nahi. Root cause + test. Root cause: reminder job sirf "active" clients dekhta tha (naya sign-up "pending" hota hai), beat sirf 9 am chalta tha (8 pm wala kabhi nahi), route "/welcome" app me tha hi nahi. Ab pending bhi, har 15 min, route /setup. Test: tests/test_onboarding_pending.py.
E44. ✅ Bug: water reminder har baar same "1 L". Root cause: message sirf "X L behind" bolta tha, X = target ka time wala hissa − log kiya; 12 baje tak kuch log na ho to roz "1 L". Goal bhi meal plan template se (Water card ka habit target nahi). Ab: Water card wala goal, sirf water habit ho to, 1 ghante me log kiya ho to nahi, text "You've had 0.5 L of 3 L today. Aim for 1.25 L by now." / "No water logged yet today…", tap = Food ki water sheet. Test: tests/test_water_reminder.py.
E45. ✅ Daily check-in default AAJ (Probid 4 Nov): Check-ins page aur Home dono aaj ka daily dikhate hain; kal ka sirf strip par kal chunne se (bhar / edit ho sakta hai). Root cause: server kal ka unsent daily default deta tha, aur strip par "aaj" tap = default din = phir kal, isliye aaj khulta nahi tha. Test: test_check_ins_and_home_open_on_today_even_with_yesterday_unsent.
E46. ✅ Home Check-ins card: Edit home me hata diya ho tab bhi kuch baaki ho (onboarding / aaj ka daily / khula weekly) to card upar dikhta hai. Edit home list me naam "Check-ins".
E47. ✅ Backend tests sab green: test DB har run par naya (`--create-db`; purana DB pichle din ka seed rakhta tha, isliye date wale tests fail hote the). Weekly/photo tests ab kisi bhi din chalte hain.
E48. ✅ Bug: app kholne me bahut time. Root cause: pehli screen se pehle app server se `auth/me/` ka jawab wait karta tha (12–30 s timeout), server slow ho to splash par atka. Ab login wala client phone me saved profile se turant khulta hai, server ka jawab peeche se update karta hai; sirf 401/403 par logout (pehle server error par bhi token mit jaata tha).
E49. ✅ Bug: onboarding par phone ka back = app band. Root cause: /setup, /setup/checklist, /setup/done app shell ke bahar hain, isliye back ka rule wahan nahi lagta tha. Ab un pages par PopScope: back = pichhla step; pehle step par "Finish setup later?" sheet (X of Y, Continue / Save, do it later); pending client /pending. Test: app/test/back_setup_test.dart.
E50. ✅ Check-ins page daily card: week strip ke neeche sawalon wali auto line ("N questions… takes about") hata di; form ka Description, warna "A quick look at how today went."
E54. ✅ Rating ke saath reason (Probid 23 Dec, D-128): Scale par cut-off ("below 8") + "Why is it below 80%?" usi sawal ke neeche inline, required, bina bhare submit nahi. Builder me rating type, cut-off aur follow-up text.
E55. ✅ Live Activities option ke saath detail (Probid 23 Dec, D-128): single / multiple choice ke har option ka apna sawal (Meditation → minutes / timing, Paani → ml), tick par usi card me khulta hai; builder me option ke hisaab se on/off, optional (Required chahe to).
E56. ✅ Steps tag (Probid 23 Dec, D-128): Number sawal par Steps tag; daily me Steps habit wale steps bhare aate hain, client sudhaar sakta hai, bhejne par habit me bhi wahi number. Habit na ho to weekly review jawabon ka average. Weekly Steps sawal = hafte ka average.
E57. ✅ Builder list (Probid 23 Dec, D-128): follow-up alag question nahi gina jaata; question card me "N follow-ups" accordion, andar har follow-up "Shows when …" ke saath.
E58. ✅ Steps par + / − nahi (Probid 23 Dec): Add steps sheet (Home + Habits) me sirf number box; +1,000 chips bhi Steps par nahi; builder me Steps tag par "Stepper − / +" option nahi dikhta.
E60. ✅ Add steps box (Probid 23 Dec): chhota box (160×44), digits normal 20 size, app jaisa focus (accent border + soft ring), bade screen par beech me modal (phone par sheet).
E61. ✅ Home purane din ka (Probid 23 Dec, phone test): saved Home sirf aaj ka ho to turant dikhe; kisi aur din ka ho to loading, fresh load (pehle 23 Dec ko "Tue, 22 Dec" dikha).
E59. ✅ Check-ins (Probid 23 Dec, D-130): kal ke daily me aaj ke answers nahi; daily number sawal par galat "Answer … first" nahi; builder me Whole number / Decimal allowed, Steps hamesha whole (8500.0 → 8500).
E61. ✅ Client profile Logs / Forms (Probid 23 Dec, D-131): Daily check-ins me naye daily form ke sawal + answers (purane Sleep/Energy/Mood nahi); Weekly me early bheja weekly turant; Forms tab me daily check-in row.
E53. ✅ Weight / number card naya (Probid 22 Dec, D-127): − / + nahi, bada typed number + unit, "since" pill; khali number me grey hint + "Same as last time". Har question type ka form bana ke daily, coach form aur weekly par bhar ke test; mile hue 5 bug theek (daily me photo / measurements chupke se gayab, coach form weight par atakna, daily field number, whole number me decimal, compare me kg).
E52. ✅ Home Check-ins card par kal ka daily bhi (Probid 22 Dec, D-126): kal ka daily nahi bheja aur abhi khula hai (aaj raat tak) to alag row "Yesterday's check-in · Open until tonight · N questions" + Fill now, aaj wali row ke upar. Tap = kal ka form (`/checkins/daily?day=`). Bhejne par row hat jaati hai; client ke start din se pehle kabhi nahi. Card bhi wapas upar aata hai (Edit home me hataya ho tab bhi). Test: test_home_shows_yesterdays_unsent_daily_as_its_own_row.
E51. ✅ Admin/trainer client Logs (Daily, Weekly, Habits, Supplements) aur client ka Check-ins strip: din sirf client active hone se. Sign-up = approve ka din (plan start baad me ho to wo); team ka banaya client = start date / joining. Habit / supplement sirf assign hone ke din se (back-dated start nahi).

### F. Workout Logger (Strong app design aur layout)
*(16 Nov: Probid ne kaha purana backup logger nahi rakhna, naya banaya Strong screenshots se (`/mnt/project-files/strong-logger-nov16/`). Decision D-89.)*

33. ✅ Layout aur behavior
    * Neeche swipe = logger mini bar me collapse (kabhi band nahi hota). Bar tap ya upar swipe = wapas khule.
    * Mini bar me workout timer aur current exercise.
    * Logger khula ho (expanded bhi) to bottom navbar hidden, main tab par wapas aaye.
    * Expanded me back = mini bar me collapse. Workout end nahi.
    * **Hua (16 Nov): saare exercises ek page par; ⌄ / back / neeche swipe = mini bar (har client page ke neeche: workout naam, time, abhi wala exercise ya Rest). Tap ya upar swipe = logger. Logger par tab bar nahi.**
34. ✅ Timer
    * Bug: timer logger khulte hi shuru hota hai (workout start par nahi) aur logger chhodte hi ruk jaata hai.
    * "Start workout" par shuru, sirf workout active hone tak chale.
    * Collapse, back ya app switch par na ruke.
    * Start timestamp persist ho, app restart ke baad bhi.
    * Active rahte ongoing notification (Android ongoing, iOS Live Activity jahan ho) — existing notification setup se: elapsed time, current exercise, set progress ("Set 3 of 5 done"). Tap = logger.
    * Finish ya reset par notification hatao. Agla workout zero se.
    * **Hua: clock sirf Start workout par (pehle Start sheet: last performed + exercises). Collapse / tab badalna / app band karna clock nahi rokta; start time server + phone par, app restart par mini bar wapas. Android ongoing notification: exercise, set line, Complete set / Pause / Skip / +30s. Finish / Cancel par hat jaata hai. iOS Live Activity parked.**
35. ✅ Finished workout aur aur sets add karna
    * Finished workout dobara khol ke sets add karne par naya segment timer zero se. Original total restart nahi.
    * Time per exercise per session store: original sets aur har baad ka addition alag.
    * Sahi total sab jagah (exercise card, summary, history), breakdown ke saath. Example: 12 min + 4 min = 16 min.
    * **Hua: Log more sets = naya segment 0:00 se; `WorkoutLog.segments` (jaise [720, 240]); total = jod (16 min).**
36. ✅ Set entry
    * +/- stepper hatao. Weight aur reps ke liye plain numeric fields, numeric keyboard, weight me decimals.
    * Placeholder propagation: set N me weight likho to N+1 se aage placeholder me dikhe. Upar ke sets par asar nahi. Placeholder ya tick tap = confirm. Reps ke liye bhi jahan sahi ho.
    * Test: 5 sets x 5 reps. Set 2 me 60 likho to sets 3–5 ke placeholder 60. Set 1 same.
    * "+ Add Set" text button (filled ya outlined nahi).
    * Completion tick turant volume, total reps, total time update kare.
    * **Hua: −/+ hata ke number boxes, phone par apna keypad (1–9, ., ⌫, −/+, RPE, NEXT), web/tablet par text box. Placeholder upar wale set se neeche (test: set 2 me 62.5 → 3, 4 me 62.5). + ADD SET text button. Tick par volume / reps turant.**
37. ✅ Previous column
    * Har set row me us exercise ke pichle session ke same set number ka weight aur reps ("60 kg x 8").
    * Tap = us set ka weight aur reps fill, aur wo Previous value disabled/light grey.
    * Divergence rule: weight ya reps Previous se alag kar do to Previous wapas dikhe (grey nahi). Original previous values stored rahein.
    * **Hua: PREVIOUS = pichle session ka same set; tap = fill, grey; value badli to wapas normal.**
38. ◐ Set number menu: set number tap = Use last time (pichle session se saare sets), Bodyweight, Set type (Drop set shamil), Rest timer for this set.
    * **Hua: SET tap = Set type (W / D / F, har ek ka ? info), Use last time, Bodyweight, RPE, Form video, Delete. Rest timer per set → G me.**
39. ✅ Drop set (Strong ka exact UI screenshots se confirm karo)
    * Drop set, set menu me ek set type hai.
    * Drop set = main weight + ek ya zyada drop weights, har ek ke reps. Strong ka structure (agar Strong har drop ki alag row banata hai to wahi).
    * Drop rows visually grouped ya marked (jaise "D").
    * Set count aur volume me ginti.
    * **Hua: Drop set = apni row, D (purple), set ke baad; volume me ginti. Warm up W (amber) volume / PR me nahi. Failure F (red).**
40. ✅ Focus metric: chuna hua metric exercise ke 3-dot menu ke paas dikhe aur menu se editable. 3-dot menu me Focus metric aur Rest timer dono.
    * **Hua: chip ⋯ ke paas (Total Volume / Volume Increase / Total Reps / Weight/Reps), tap = menu, client + exercise ke liye save (`me/exercise-prefs/`). ⋯ menu: How to do it, Past workouts, Start rest timer, Focus metric (Replace / Remove / Superset client ko nahi).**
41. ✅ Form video (per set)
    * Har set par video (ya Strong per exercise karta hai to wahi, confirm karo).
    * Sirf workout finish par submit.
    * App chhod ke wapas aane par selected video bana rahe.
    * Submit se pehle change ya remove ho sake.
    * Finish screen batae kis exercise aur set me video hai, confirmation ke liye.
    * **Hua: set menu → Form video (record / gallery), set par camera badge, change / remove, sirf Finish par upload; app band karke wapas aane par bhi rehta hai. Finish sheet batata hai kitne videos jayenge.**
42. ✅ Cardio (KM ki jagah BPM) *(code me abhi `distance_km` hai: `backend/apps/training/models.py`)*
    * KM field hatao, BPM lagao.
    * Admin plan builder me har cardio exercise ke liye target BPM range (min, max) set kare. Client ko us exercise par range dikhe.
    * Client jo BPM mila wo log kare.
    * Admin target vs actual saath me dekhe jahan bhi exercise aaye: client workout detail, history, activity feed detail.
    * Cardio volume me nahi ginta.
    * Purana KM data nahi rakhna. Sirf BPM.
    * **Hua: `distance_km` hata ke `bpm` (migration training 0008). Admin builder + client plan drawer me Min / Max BPM (30–250). Client ko 'Target 120–140 bpm', MIN · BPM log. Coach logs me target vs actual. Cardio volume me nahi.**
43. ✅ Exercise edit drawer
    * Bug: drawer me sets field badalte hi peeche ka exercise turant badal jaata hai.
    * Drawer ke changes draft me rahein. Exercise sirf Done tap par badle.
    * Done ke bina band (back, neeche swipe, bahar tap) = draft discard.
    * Done ke baad exercise aur totals turant update.
    * Notes field ke neeche ka divider hatao.
    * Har screen par jahan ye drawer use hota hai.
    * Root cause batao (expected: drawer inputs live exercise state me seedha likhte hain, local draft me nahi) aur regression test.
    * **Hua: root cause = drawer ke inputs seedha live exercise map me likhte the. Ab draft copy (`ExerciseDrafts`), Done par hi apply, band karne par discard. Footer ki line hata di. Test: app/test/exercise_drafts_test.dart.**

### G. Rest Timer (per exercise, per set type)

44. ✅ Exercise 3-dot menu me "Rest timer" option (Strong jaisa).
    * Working, Warm-up aur Drop sets ke alag durations, minutes:seconds me enter, seconds me store.
    * Current workout ke current exercise par lage aur us exercise ke agle workouts ka default ban jaye, jab tak badla na jaye.
    * **Hua:** exercise ⋯ → Rest timers sheet: Working / Warm-up / Drop, −/+ 15 s ya quick picks (Off–15:00), seconds me save. Aaj ke workout par turant lagta hai aur `PUT me/exercise-prefs/<exercise>/` se agle workouts ka default (ClientExercisePref.rest_*).
45. ✅ Per-set rest timer
    * Set number menu ka "Rest timer for this set" sirf us set ka rest.
    * Set row ke neeche dikhe, edit ya remove ho sake.
    * Per-set value exercise default ko override kare.
    * **Hua:** set menu → "Rest timer for this set" (sheet: −/+ 15 s, quick picks, Use exercise rest, Save). Har set ke neeche patli rest line (2:00, "· this set" jab override ho). SetLog.rest_seconds.
46. ✅ Swipe management
    * Set row par left swipe = delete: undo snackbar, ya set me data ho to pehle confirm.
    * Rest timer row par left swipe = delete.
    * Rest timer row tap = duration editor.
    * Smooth animations.
    * **Hua:** set row left swipe = delete + Undo; set me data / tick ho to pehle "Delete set?" confirm. Rest line left swipe = is set ka rest Off (Undo). Rest line tap = editor (chalte rest par rest sheet). Line 18 px, chalte rest me poori line bharti. Neeche ka rest bar hataya (Probid 16 Nov).
47. ✅ Admin-defined rest timers: plan builder me set, client logger me dikhen. Admin lock kar sakta hai. Lock na ho to client workout me badal sakta hai, aur admin planned vs actual rest dekh sake.
    * **Hua:** plan builder (library + client plan drawer) me Rest after warm-up / drop set + "Lock rest" toggle (ProgramExercise.rest_warmup_seconds, rest_drop_seconds, rest_locked; migration training 0009). Locked = client ko read-only + toast, server 409 `rest_locked`. Coach Logs me "rest 1:45 / 2:00". Lock rakhna hai ya nahi = Probid ka jawab baaki (card).
48. ✅ Rest sheet (workout ke dauran) (Strong jaisa)
    * Set complete par, us set ke liye rest duration ho to timer apne aap shuru.
    * Sheet navbar ke upar neeche: bada countdown, bada saaf Pause, Reset, Skip, +15 s, -15 s, aur chhupane ke liye X.
    * X UI chhupata hai, timer background me chalta rahe.
    * Rest khatam = timer finish aur sheet band.
    * Home ya dusre page par jao to timer chale aur chhota rest indicator dikhe. Tap = sheet wapas.
    * Rest state persist, rest period ke andar app restart par bhi.
    * App background me ho to shade me rest-finished notification (existing notification setup).
    * **Hua:** tick par rest apne aap shuru, Strong jaisi sheet (bada ring, −15 / Pause / +15, Reset, Skip, Next up, X chhupata). Timer end-time se chalta (sleep / restart ke baad bhi sahi, 'workout:live' cache me). Mini bar me Rest. Android: rest khatam par shade notification (exact alarm, APK chahiye).
49. ✅ History me rest data: har set ka actual rest store, sirf planned nahi (planned 2:00, actual 1:45 agar jaldi skip). History aur workout detail me planned vs actual.
    * **Hua:** SetLog.rest_planned + rest_actual (seconds) save; client past workout aur coach Logs detail me "rest 1:45 / 2:00".
50. ✅ Sound aur haptics: set complete aur rest finish par. Device silent mode ka respect. Settings me sound aur haptics toggles.
    * **Hua:** set tick = medium haptic + click, rest khatam = heavy haptic + sound. More → "Workout sound & vibration" me Sound / Vibration toggles (phone par save). Phone silent ho to system sound nahi bajta.

### H. Workout Edit aur Timing

51. ✅ Sirf kal ka finish hua workout edit ho sakta (Train strip me kal → "Edit workout"); aaj ka logger me hi (Log more sets), purane din sirf dekhna (Probid 18 Nov). Har save nayi version (WorkoutEdit: purani values + kya badla), khali save par version nahi (Probid 18 Nov).
51b. ✅ Logger ek Strong panel (Probid 17 Nov): neeche head tab bar ke upar, ungli se upar / neeche, status bar me nahi, band nahi hota; set tick / skip / delete / rest khatam pe sound; khali KG pe tick button shake; notification aate hi sound.
51c. ✅ Notification Strong jaisi (Probid 17 Nov): khali box → Add values + Open; exercise poora → agla; set baaki → us exercise ka naam + Open; sab done → Workout finished + Finish workout / Return to workout. Set tick par rest sheet nahi khulti.
51d. ✅ Rest: top bar me sirf chhota rest time + neeche patli progress line; set line par bada timer nahi; aakhri 3 sec 3 buzz, phir ring bell sound (Probid 17 Nov).
51e. ✅ Finish = turant save, timer band; finish page baad me bhi (Train → Rate it); chhota bar "Finished · rate it" jab tak bheja nahi; panel swipe atakna fix (Probid 17 Nov).
51f. ✅ Home: card order sirf us device par (DB nahi); Check-ins default card ka message; coach note cards bubble style (Probid 17 Nov).
51g. ✅ Coach ko dikhe client ne rest kitna badla: "rest changed 2:00 → 1:00" (Probid 17 Nov). Lock option rehta hai.
51h. ✅ Rest ki ghanti: WWE ring bell, media volume par, thodi dheemi (Probid 17 Nov).
51i. ✅ Rest chalte waqt Strong jaisa poori width ka rest progress bar, andar time (Probid 17 Nov).
51j. ✅ App bahar ho aur notification hata do to wapas aaye (Android foreground service). Phone par test baaki (Probid 17 Nov).
51k. ✅ Plan builder aur exercise edit drawer me Rest / warm-up / drop rest: minutes + seconds wheel (Probid 17 Nov).
51m. ✅ PREVIOUS column me pichla set failure tha to lal "[F]" (Strong jaisa, Probid 17 Nov).
51n. ✅ "Still working out?" sheet par Keep going ke baad "Timer keeps running" toast nahi (Probid 17 Nov).
51o. ✅ Band logger bar Strong jaisa: din ka naam + time beech me, rest time usi ke paas progress line ke saath (Probid 17 Nov).
51p. ✅ Set number aur Previous par tap splash; Previous khaali / use ho chuka ho to shake (Probid 17 Nov).
51q. ✅ Home notification sheet: tap par read + sahi page khule (Probid 17 Nov).
51r. ✅ Log more sets (aaj ka): Discard whole workout + Restart pura naya; kal ka discard / restart nahi (Probid 17 Nov).
51s. ✅ Finish par Strong jaisa: Complete unfinished sets / Discard unfinished sets / Cancel (Probid 17 Nov).
51t. ✅ App exit sheet: workout chal raha ho to sirf bold line "Your workout is still running...", Resume button nahi (Probid 17 Nov).
51u. ✅ Finish sheet saaf: chhote buttons (34), exercise list bina bahar ke border (sirf rows ke beech line), har row "x of y sets", kuch naya nahi joda (Probid 17 Nov).
51v. ✅ Phone par logger sound nahi aa rahe the: har sound ka player pehle se taiyar (context, mode, file await), sab media player par, logger khulte hi load. Phone APK par test baaki (Probid 17 Nov).
51w. ✅ App band (swipe) ho jaye to bhi workout timer chalta rahe aur notification bana rahe (foreground service); 17 Nov wala "band par pause" Probid ke kehne par hataya (18 Nov). Phone test chal raha.
51x. ✅ Phone par page transition native jaisa: andar ka page right se slide, neeche wala thoda left; Back par ulta; tab change fade (Probid 18 Nov).
51y. ✅ Skeletons: Home (hero, week strip, cards), More / Notifications / My activity; notifications ki pichli list turant dikhe (Probid 18 Nov).
51z. ✅ App start / sign out: session na ho us frame me grey error box nahi, plain page (phone log 18 Nov).
52a. ✅ App swipe karke band ho aur workout chal raha ho: notification shade se hatane par bhi wapas aaye (app ka Dart engine screen ke baad bhi chalta, MainActivity cached engine) (Probid 18 Nov). Phone check baaki.
52b. ✅ Logger me toast Cancel workout ke theek upar (shell ki mini bar wali value jeet rahi thi) (Probid 18 Nov).
52c. ✅ Main tabs (Home, Train, Food, Progress, More) blink nahi: tab order me left / right se slide (Probid 18 Nov).
52d. ✅ Rate baaki workout ka neeche bar / drawer nahi; Train ka "Rate it" button hi rating kholta (Probid 18 Nov).
52e. ✅ Train day card par equipment ka icon dumbbell (pin location jaisa lagta tha) (Probid 18 Nov).
52f. ✅ Start / Continue / Log more sets button right me, text jitna (Train + Home) (Probid 18 Nov).
52g. ✅ Home workout rows ke sets × reps aur Train "Strength" ke saamne "2 exercises · 7 sets" right edge par (Probid 18 Nov).
52h. ✅ Coach client profile: meal aur exercise drawer me ‹ › dabane par upar ka heading bhi badle (Probid 18 Nov).
52i. ✅ Notifications: pull to refresh sach me server se laata; ab refresh ke waqt upar 2 skeleton rows, phir naya data (Probid 18 Nov).
52j. ✅ Workout ka chhota bar sirf main tab pages (Home, Train, Food, Progress, More) par; andar ke pages par sirf jab panel khula ho (Probid 18 Nov).
52k. ✅ Train day card: button ke left me "x of y exercises done" + progress bar, ek hi row; Start / Continue button chhota (small) Train + Home par (Probid 18 Nov).
52l. ✅ Home workout card: "+ N more" nahi, hamesha "See all in Train" left me aur Start / Continue button right me, ek row (Probid 18 Nov).
52m. ✅ Home Edit / Add card: Check-ins "(default)" drag list me, Add card sheet me ticked, wahin untick / tick; Add card button hamesha (Probid 18 Nov).
52n. ✅ Debug run me "used after being disposed" errors: sab page controllers SafeNotifier (Probid 18 Nov).
52o. ✅ flutter run (debug) me workout sounds nahi aate the: iOS audio setting (ambient + mixWithOthers) debug assert me fail; mixWithOthers hataya (Probid 18 Nov).
52p. ✅ Strong jaisa header (phone): upar sirf Back + bina box wale icons (tap par splash), page ka bada title content ke andar scroll ke saath. More, Notifications, Profile, Activity, Train, Food, Progress, Habits, Check-ins, Library, About. Train History, Food Log food, Progress past logs / Log weight, Mark all read ab icons (Probid 18 Nov).
52q. ✅ Debug: logger band hone par "Null check operator" (dispose me MediaQuery) fix (Probid 18 Nov).
52r. ✅ Back button: chevron "<" ki jagah poora ← arrow, bina box, tap par splash, har sub page (Probid 18 Nov).
52s. ✅ Mark all read: icon nahi, text button (bina box), tap par splash (Probid 18 Nov).
52t. ✅ Chhote tabs (text jitni width) + left/right swipe se tab badle: Habits Day/Week, Check-ins past check-ins, Food My plan / Food log, Food log page, Progress weight/body (Probid 18 Nov).
52u. ✅ Food log khali ho to accha empty state (icon + title + line), Food page aur Food log page dono (Probid 18 Nov).
52v. ✅ Library: 'Try' quick chips hataye, list me "note from ..." text nahi sirf icon, "by Vimal / Aman" line hataye (Probid 18 Nov).
52w. ✅ PDF sheet: pages haath se left/right swipe; Download aur Save for later comment out; Mark as done chhota button (Probid 18 Nov).
52x. ✅ Article text sundar: lead para, headings, bullets, numbered steps, quote, bold/italic (Probid 18 Nov).
52y. ✅ Sheet upar tap se band karte waqt thoda upar jaake band hota tha: tab bar sheet jaane ke baad wapas aata hai, ab seedha neeche band (Probid 18 Nov).
52z. ✅ App khula ho tab toast ke saath phone tray me bhi notification (Android channel "Messages and reminders", tap par wahi page; iOS foreground banner). Library 'Saved' filter aur bookmark button hata diye, need nahi thi (Probid 18 Nov).
53a. ✅ Phone pages: scroll par top bar ke neeche halki shadow; bada page title scroll ke saath bar me chhota title ban jaata (Strong) (Probid 18 Nov).
53b. ✅ Kisi page se Home jaate waqt jaata hua page upar status bar ke neeche khisak jaata tha: ab har page apna status bar gap khud rakhta hai (Probid 18 Nov).
53c. ✅ Notifications aur Library list phone par screen ke edge tak (card margin nahi, sirf upar-neeche line, CaBleed); andar ki padding pehle jaisi. Page ka bada title scroll ke saath 1:1 upar khisakta aur chhota hota, bar me pahunch kar left me ruk jaata (Strong History jaisa, Probid 18 Nov).
53d. ✅ Top bar shadow sirf jab title poora bar me aa jaaye, sirf neeche; title 29, kam bold (Strong); Android edge stretch in pages par band, smooth (size / side ka step ease); sub line content me hi (Probid 18 Nov).
53e. ✅ Library: chhoti list bhi scroll hoti (title bar me jaa sake), list rows thode chhote (Probid 18 Nov).
53f. ✅ Logger set type (Warm up / Drop set / Failure) ka ? ab beech me card, X se band (Strong) (Probid 18 Nov).
53g. ✅ Food "+ Log food" aur Progress "+ Log weight" bar me naam ke saath (sirf icon se samajh nahi aata tha); page title upar, icons ke theek neeche (khali jagah kam) (Probid 18 Nov).
53j. ✅ Edit workout ab Strong jaisa poora page (sheet nahi): upar X (badla ho to "Discard changes?" poochta) aur ✓ (save); har exercise SET · PREVIOUS · KG · REPS · ✓, tick wali row hari, sirf tick sets save; khali set tick karo to PREVIOUS ki values aa jaati; ⋯ / time line se start-end. Aaj ka aur kal ka edit, kal ka chhoota "Log workout" bhi isi page par (Probid 19 Nov).
53k. ✅ Workout History page (sheet nahi, Train bar me "History" button): mahine ke hisaab se cards — naam, din + time, Sets (3 × Squat) / Best set, time · kg · PRs. Card tap → workout page: har set, 1RM, Personal best badge, neeche time · kg · PRs. "Perform again" nahi (Probid 19 Nov).
53l. ✅ Progress → History: Strong bar (title upar bar me jaata), har log alag khulta: workout apne page par, meal / check-in / weight chhoti sheet me (Probid 19 Nov).
53m. ✅ Bar ke "Log food" / "Log weight" / "History" buttons: halka neela background, chhoti height (32). Home ki ghanti bina box (More jaisi) (Probid 19 Nov).
53n. ✅ Swipe tabs ab slide hote: content ungli ke saath chalta, naya tab side se aata (ek dum nahi badalta) — Progress photos sheet, Add photos, Photos page, Compare, aur Food, Habits, Check-ins, Progress, PDF pages (Probid 19 Nov).
53o. ✅ Progress → History me Weight tab dabane par crash ("Build scheduled during frame", CaPinned scroll) theek: layout ke beech aayi scroll update agle frame me (Probid 19 Nov).
53p. ✅ Workout history aur workout page me rang: rangeen icon tiles, time / kg / PR pills, Edited tag, set labels rangeen, loading par skeleton (Probid 19 Nov).
53q. ✅ Discard / "sets not ticked" / photo delete jaise confirm phone par screen ke beech dialog; baaki sheet hi (`confirmAction(center: true)`) (Probid 19 Nov).
53r. ✅ Food history page (/food/history, Food bar me "History"): har din ka card (meals logged, kcal bar vs target, protein / carbs / fat pills), din kholo to /food/history/<date> me macros, har meal ke foods, other food, water. Skeleton (Probid 19 Nov).
53s. ✅ Food page ke neeche "Ate something else" button hataya (Probid 19 Nov).
53t. ✅ Water history sheet ki jagah page (/food/water, Home se ?from=home): 12 hafte, skeleton (Probid 19 Nov).
53u. ✅ Check-in history page (/checkins/history, Check-ins bar me "History"): Weekly / Daily (tap ya swipe), total / sent / missed cells, mahine ke hisaab se cards, coach reply. Check-ins page se "Past check-ins" card hataya (Probid 19 Nov).
53v. ✅ Har history page ka saaf naam: Workout history, Food history, Water history, Check-in history; Progress wala "All history" (Probid 19 Nov).
53w. ✅ Food history ke upar averages aur din page ke Calories / Protein / Carbs / Fat ek saade white card me; Check-in history ke stats ek card me (In all / Sent / Missed), list items saaf (pill title ke saath, missed grey), tabs poori width thoda andar; All history me har log alag card, bada icon (Probid 19 Nov). Khali din abhi bhi khulte hain (Probid: rehne do).
53x. ✅ Stats bilkul saade nahi, thode ache: HistStats card (rangeen icon / dot, number, target ki patli bar) — Food history averages, Food din ke macros, Check-in history (In all / Sent % / Missed %). All history me meal ka item Food history jaisa (kcal bar + protein / carbs / fat pills). Sent check-in: Replied / Waiting / Sent pill, weight / change / photos ya sleep pills, coach reply box (Probid 19 Nov).
53y. ✅ Edit workout / kal ka Log workout page logger jaisa: set number tap = menu (Warm-up / Drop / Failure + ?, Rest after this set, Delete set), toggle nahi; exercise ke paas sirf focus metric chip (⋯ hataya); tick par sound; khali set par tick / PREVIOUS tap = vibrate + hilna; bar ke neeche shadow (scroll par); har set ke baad rest line (tap = rest badlo, swipe = no rest) aur rest save hota hai (Probid 19 Nov).
53z. ✅ Workout history page: har set ke neeche kitna rest liya (aakhri set ke baad nahi), set type W/D/F; pull to refresh par Notifications jaisa skeleton (list aur workout dono); kal ke workout par bar me ⋯ → "Edit this workout" (sirf kal) (Probid 19 Nov).
53za. ✅ Back wale pages par bada title thoda neeche (back arrow se door) (Probid 19 Nov).
53zb. ✅ Train → Start workout: sheet ke peeche ab Train dikhta hai (dim), safed nahi; tab bar bhi peeche; Start par wahi logger khulta hai (Probid 19 Nov).
53zc. ✅ Food din page ka stats card chhota: icon ke saath label + number, neeche patli bar aur "of …" (Probid 19 Nov).
53zd. ✅ Start workout sheet me exercise ke letter (R / L / W / D) ki jagah number 1, 2, 3, 4 (Probid 19 Nov).
53ze. ✅ Food page meal cards ache: state ka rangeen tile, naam, time · kcal, protein / carbs / fat chips, har food ke aage dot (eaten hara, skipped amber); Today's calories card ke macros saaf (dot, bold number / target) (Probid 19 Nov).
53zf. ✅ Today's calories sheet naya: Eaten aur Left bade number, ek bar, Target / Still ahead do lines; macros alag card me; neeche ka description ek chhota info box (Probid 19 Nov).
53zg. ✅ Log food cards ache: meal card me tile + plan + "+kcal" pill, khali state soft box; "Can't find the exact food?" tile ke saath; har food ke aage tile (apna food purple) (Probid 19 Nov).
53zh. ✅ Log food "Quick add" card alag aur naya: garam rang ka header band (tile + line), Calories / Protein / Carbs / Fat halke rangeen boxes (dot, naam, unit, bada number, gol − +), Off-plan ek soft row, Create custom food + blue Quick add (Probid 19 Nov).
53zi. ✅ Log food (phone): foods ek white section kinare se kinare tak; uske andar header (tile, All foods / Recent / My foods, kitne foods), search bar aur tabs; rows 16 se (Probid 19 Nov).
53zj. ✅ Food page "This week" card naya: tile + naam + avg line + Goal chip, saat gol bars (halka track, din ka bhara hissa), chuna din kaala gola, neeche ek line me din ke numbers; extra lines hataye (Probid 19 Nov).
53zk. ✅ Quick add follow-up: header band bhi white (pink nahi), boxes saade white (rang sirf dot me), Off-plan row white + line (on par amber), − + halke grey gol; card ka kona header band se nahi dhakta (line upar se); All foods ka search bar white + line, tabs white track + blue chuna tab (grey transparent jaisa nahi lagta) (Probid 19 Nov).
53zl. ✅ Food This week se Goal chip hataya (upar Today's calories me target hai). Logger me set ka Bodyweight ab dikhta hai (KG box me BW / BW+5, upar ke set ka kg nahi leta). Edit / Log yesterday me bhi set menu me Bodyweight. Log yesterday par ✕ hamesha discard poochta hai, ✓ save se pehle poochta hai (Probid 20 Nov).
53zm. ✅ Reset to master 500 fix (transaction + notification queue error safe), page load ke 401 band (token pehle refresh), Log yesterday me aakhri set delete par exercise rehti hai, logger ⋯ se Past workouts hataya, khaali day name par muscle groups wala naam (Train + Home), Train week strip Food jaisi, Home bell → Notifications page (Probid 20 Nov).
53zn. ✅ Edit workout (aaj/kal) par Delete this workout (audit version ke saath), tick par rest sheet neeche se (logger + Edit / Log yesterday), rest sheet ka Next up card naya (Probid 26 Nov).
53zo. ✅ Exercise details Strong jaisa (swipe tabs About/History/Charts/Records, 1–12 reps table), guide me Today's target + details ek card, video scroll fix, Edit/Log yesterday me Reset workout (Probid 27 Nov).
53i. ✅ Train par purane din ke buttons chhote (Start workout jaise): "Back to today" left, "Edit workout" / "Log this workout" right, ek row me; akela ho to Back to today chhota (Probid 18 Nov).
53h. ✅ Train exercise list phone par bina card border, screen ke edge tak, sirf upar / neeche / beech me line (Probid 18 Nov).
51l. ⏸️ Baad me (Probid 17 Nov: "abhi nahi"): exercises ke beech ka rest. Coach plan me do exercises ke beech rest rakhe; tab last set ke baad exercise ka rest nahi, ye beech wala chale.
51a. ✅ Kal ka workout (Food jaisa, Probid 17 Nov): strip me kal chuno, chhoota ho to "Log this workout" (start/end + sets), kiya hua ho to "Edit workout". Naya log sirf kal ka (backend bhi rokta hai); purana kiya hua History se edit ho sakta.
52. ✅ Editable: sets (add / remove, exercise ke saare sets hata do to exercise hat jaati), weight, reps, set type (SET pe tap), rest, start aur end time. Naya exercise client nahi jodta (rule).
53. ✅ Start/end badalne par duration, date, time breakdown, sets done, volume dobara.
54. ✅ Probid 18 Nov: History se Edit nahi (sirf kal, Train se). History ka workout detail Strong jaisa: upar time / volume / PR / effort line, har exercise ka naam aur sets seedhi rows (SET, KG × REPS, REST), W/D/F rang ke saath. List me "· edited".
55. ✅ Finish ke baad "Log more sets" alag segment (pehle se tha); Edit sheet me segments ka note. Time edit karne par ek segment ban jaata.
56. ✅ Coach ko client profile ke workout me "Edited · version N" + kya badla, activity me "edited a workout", live update bhi.

### I. History aur Exercise Details

57. ✅ History *(26 Nov: day sheet/History pages 19 Nov me bane; ab BW (72 kg), rest planned vs actual, cardio BPM target vs actual)*
    * Existing day bottom sheet us din ki history full page jaisi detail ke saath dikhaye.
    * Saare past workouts aur meals ke liye alag History page. Ooonchi rows (Strong jaisi): date, workout name, duration, volume, sets.
    * Title ke right me calendar icon = calendar. Completed workouts wale din marked, tap = us din ki sheet.
    * Day sheet: saare exercises, har set ka weight, reps, rest taken, set type, jahan relevant Previous. Total volume aur total time. Cardio me target BPM range aur actual BPM.
    * Bodyweight sets par us waqt record hua body weight: "BW (72 kg)".
    * Rest: har set ka planned aur actual.
58. ✅ Accuracy checks *(26 Nov: tests/test_exercise_details_i59.py — ek workout ke volume, body weight, rest, per-exercise totals, time client/History/staff me same; koi galat value nahi mili)* (test data se verify, galat value ka root cause): session volume, session duration (added sets samet), rest taken vs planned, per-exercise totals, bodyweight sets par body weight. *(Phase 1 shared calc module `apps/common/calc.py` D-82 ban chuka hai, volume rule ek hai)*
59. ✅ Exercise details (client mobile) *(26 Nov: exercise_details.dart; logger naam / ⋯ History & records, Train list, Workout history; staff client profile → workout → exercise naam)*
    * Tabs screenshot ki bottom sheet jaisi style me: Overview, History, Records.
    * History: us exercise ke saare past sessions (date, sets, volume). Tap = session details.
    * Records: sabse bhaari weight, best session volume, kisi weight par sabse zyada reps, har ek ki date ke saath.
    * Admin aur trainer client profile me yahi History aur Records dekhein.

59a. ✅ Exercise details Strong jaisa, round 2 *(Probid 30 Nov, screenshots + video)*
    * About me guide ka sab: media (play dabate hi chhota clip wahin loop me chale, duration badge), Instructions + MORE, Body part, Also works, Category (lift = equipment, cardio = Duration), Equipment, Level, Rest timer, Form cues, Your numbers. Cardio par sirf relevant rows.
    * Naya guide page: start-workout sheet me "?" = bina tabs ka page, title sirf exercise ka naam. Media, Instructions, Body part, Category, Rest timer.
    * Records type ke hisaab se: weight (1RM, max weight, max volume, 1–12 table, Lifetime total reps / volume), bodyweight (max volume added, max reps, max weight added, Lifetime total reps / weight added), duration (max duration, Lifetime total duration).
    * Charts type ke hisaab se: weight (est. 1RM, max weight, total volume, best reps), bodyweight (total volume added, best reps, total reps), duration (total duration, best set duration).
    * Media kahan se: licensed exercise animation library ya Vimal ke apne chhote clips; admin har exercise par video / GIF cover upload kare. Strong ki images copy nahi.
59b. ✅ Add exercises + Skip exercise *(Probid 30 Nov; pehle ka "client add exercise nahi" rule Probid ne badla)*
    * Logger, Edit today, Edit yesterday, Log yesterday: last exercise ke neeche "Add exercises" (search, muscle filter, A–Z, multi-select, ✓ Add). Added exercise par "Added by you"; coach ko "Added by client".
    * Skip: logger ⋯ "Skip exercise" / edit pages par ✕. Reason poochta hai (Pain, equipment busy, time, tired, Other + text), phir "Replace with another exercise" ya "Skip". Skipped row kata hua naam + reason + UNDO. Workout history aur coach ke workout detail me Skipped · reason · kya kiya instead.
59c. ✅ Admin exercise form: "Client logs" me naya "Bodyweight" type (records / charts bodyweight wale). Baaki fields (instructions, cues, muscles, also works, level, video, cover) pehle se the.

59d. ✅ Exercise library import (Probid 30 Nov): open exercises dataset ka data (MIT) `import_exercise_dataset` command se. *(GIFs: Probid 5 Dec "nahi karna", list se hataya)*

### J. Habits aur Logging Modals

60. ✅ *(30 Nov check: Habits page aur Home par counter habit = Add / Add steps sheet, sleep = Log sleep sheet, tick = Yes/No confirm; pehle hi bana hua)* Step/tick habits (jaise Sleep steps): tap = manual entry field wali sheet. Aise sab habits ke liye same pattern.
61. ✅ *(30 Nov check: ek hi water sheet Home / Food / Habits par: − / amount / +, Save par hi save)* Water: +/- ya quick-add, phir Save se commit (har tap par save nahi). Saved total dikhao.
62. ✅ *(30 Nov check: target coach ka — water habit ka target, warna meal plan ka water, warna 3 L (`nutrition/services.py water_goal`); client sheet par "set by your coach", edit nahi kar sakta)* Water target: admin client profile par set kare aur client ke water card par dikhe. Client edit nahi kar sakta. *(code me `water_ml` hai `backend/apps/nutrition/models.py:112`, par admin-only edit verify nahi)*

### K. Onboarding (Client)

63. ✅ Continue dabane par agle step ke top par scroll. *(30 Nov, Back / step tab par bhi)*
64. ✅ Har sawal ko number do (1, 2, 3...). *(har step me 1 se, admin ke extra sawal bhi)*
65. ✅ Required sawal unanswered ho aur Continue dabao to pehle unanswered sawal par scroll aur focus. *(text box ho to cursor usme)*
66. ✅ Submit "I agree" tick hone tak disabled, tick karte hi turant enable.
67. ✅ Yahan select ki images fixed pipeline use karein aur step preview me dikhein. *(5 Dec: step me photo dikhti thi; "You're all set" summary me Measurements row ke neeche teeno photo bhi)*
68. ✅ *(30 Nov, 72 ke toggles se: plan nahi = check-in cards nahi; water card sirf water habit par)* Naye user ko jiska plan nahi, abhi water card aur daily/weekly check-ins dikhte hain. Ye sirf tab dikhein jab enabled ho (client profile toggles aur plan editing).

### L. Progress aur Comparison

69. ✅ *(30 Nov: Progress → Compare weeks icon, `/progress/weeks`, `me/compare/`; week A vs B ‹ › se, workouts, meals, check-ins, habits, body, B better = green)* Week-by-week comparison: do ya zyada weeks chuno, adherence, weight, measurements, workouts, volume, duration, sets compare. *(pichla D-74 "Progress Week by week" rollback bundle me)*
70. ✅ *(30 Nov: Compare weeks me "Best set per exercise" A vs B, tap = exercise details)* Per-exercise comparison (jaise Bench Press is hafte vs pichle hafte).
70a. ✅ Phone test feedback round *(Probid 30 Nov 14:24)*
    * ✅ About: upar sirf image / video / GIF (warna icon), muscle figure neeche "Muscles worked" card me; "Your numbers" tiles, last time sets chips.
    * ✅ Quick guide (?): zyada details (facts, steps, muscles, form cues), upar media / icon.
    * ✅ Play button hata: uploaded video khud chalta hai (muted loop, tap = pause), YouTube seedha player.
    * ✅ Add exercises picker: workout me pehle se wale ticked + "In this workout".
    * ✅ Logger + edit: "Added" chip, exercises ke beech line, bade titles, ADD EXERCISES bina border, skipped card saaf, added = Remove, coach wale = sirf Skip / Replace, replacement skipped ke theek neeche, Undo par "replacement rakhein ya hatayein".
    * ✅ Train strip: 2 weeks (Last week + This week), tap turant highlight.
    * ✅ Rest change ke baad wahi rest sheet wapas khulti hai.
    * ✅ Page title thoda bada (31).
70b. ✅ Body fat calculate, log nahi *(client spec, Probid 30 Nov)*: US Navy formula inches me (cm / 2.54), height profile se, sex profile se. Fat mass = weight × BF% / 100, lean = weight − fat. Weekly check-in (client sheet + coach Check-ins + client profile logs) par "Body composition (estimated)": Est. body fat / Est. fat mass / Est. lean mass + pichle se change. Coefficients `GymSettings.body_fat_formula` me (backend se badal sakte). Neck default measure, body fat input hata. Note: women ka −104.912 cm wala constant hai; inches ke saath same answer ke liye −78.387 use kiya (72/98/32 cm, 163 cm = 28.2% dono se).
71. ✅ *(5 Dec: Probid — Home card me comparison nahi chahiye, jo hai wahi theek)* Home progress card wahi data source use kare. *(Home Progress card tabs `89658d4` Progress page ke numbers se; comparison ke saath jodna baaki)*

70c. ✅ Phone test round 2 *(Probid 30 Nov 15:13)*
    * ✅ Train strip Food jaisi: 14 din ek row me swipe, is hafte par khulti, poora box tap.
    * ✅ Native feel: har list ke end par halka rubber-band (bouncing scroll).
    * ✅ Edit / Log workout: Reset + Delete ab naam ke ⋯ me (Workout time bhi), time sheet naya (length upar, Start / End tiles). Logger ⋯ "Restart workout" ek line.
    * ✅ Finish workout page simple: tick, 4 numbers (time, volume, sets, PRs), best set list, effort + note.
    * ✅ Tabs Exercise details jaise: agla tab finger ke saath dikhta hai (Progress, Food, Progress photos, Photo compare); All history ranges aur Check-in history bhi slide.
    * ✅ Compare weeks: Week A / B dabao = weeks ki list, ‹ › bhi; A vs B cards.
    * ✅ Weekly check-in measurements: tiles (last / change), live Est. body fat / fat mass / lean mass.
    * ✅ Onboarding: har sawal ek layout (title upar), har single pick same option cards, multi = tick cards, phone par step tabs, "Next" button, mobile number country code (+91 default), faltu lines hatayi.
    * ✅ Video: autoplay nahi, normal player controls (play, seek, full screen); YouTube ke apne controls.
    * ✅ Admin client food plan → Swap → Pick an alternative → All foods: search bar (poori library), % match ke saath.

70d. ✅ Phone test round 3 *(Probid 30 Nov 16:54)*
    * ✅ Stretch wapas pehle jaisa (app ka apna bouncing scroll hataya).
    * ✅ Week strip ek tap me: Train, Food, Habits, Check-ins me tapped din turant select dikhta hai (pehle data aane tak highlight nahi hota tha, isliye 2-3 tap lagte the).
    * ✅ ADD EXERCISES: na background na border, sabse last; aakhri exercise ke neeche bhi line (logger + edit).
    * ✅ Check-ins: Start / Fill buttons chhote (text jitne); har card par kab hai wali line (daily / weekly schedule).
    * ✅ Trainer sheet: Next session card sirf session ho tab, Add to calendar usi me; check-in times hataye (ab Check-ins page par).
    * ✅ Progress: Body measurements card = abhi + pichla; naya page /progress/measurements (har measurement now / before / since start, har entry); Log measurements sheet tiles + "Your entries" → page; Log weight sheet naya; Strength sheet (Best / Started / Gain, graph, recent); Compare chip → timeline Compare page (upar Apart / Weight / measurement change).

70e. ◐ Phone test round 4 *(Probid 30 Nov 17:31)*
    * ✅ Pick an alternative → All foods: poori library (group ki limit nahi), search par 60 tak; pehle 8 hi aate the aur kcal filter kuch foods chhupa deta tha. (Backend: deploy ke baad hi LIVE app me dikhega.)
    * ✅ Forms: Yes / No ke follow-up sawal. Builder me har sawal par "Show this question: Always / Only if question N is Yes". Follow-up sirf Yes par dikhta hai aur Required sirf tab; No par skip, purana jawab bhi nahi rakhte (check-ins + onboarding extra sawal).
    * ✅ Builder: Number sawal par Unit picker, tag ke hisaab se: weight kg / lb, height aur body sizes cm / in (onboarding ke weight / measurement fields bhi). Client usi unit me bharta hai; Progress me kg / cm me convert hokar jaata hai.
    * ✅ Onboarding: phone ka status bar (time, network) ab dikhta hai (dark icons light page par).
    * ✅ Onboarding aaj submit hua to aaj raat tak edit: Home + Check-ins card "Sent today · Edit answers".
    * ✅ Weekly check-in: day lock hata, kabhi bhi bhar sakte. Due din nikal gaya to 2 din "Fill this", phir agla (wo bhi turant bhar sakte). Reminders due din se hi.
    * ✅ Settings: naya Privacy & security page (who sees data, photo sharing, usage data, change password, logged-in devices, download data, privacy policy, terms, delete account). About me sirf app info (version, What's new, Rate, licences). Help & support: Report a problem + gym contact; Common questions hataye.
    * ✅ Loading: Food, Train, Habits pehli baar skeleton (spinner nahi). Week strip par naya din = neeche skeleton, aas-paas ke din pehle se load (dobara tap turant). Check-ins daily card bhi skeleton.
    * ✅ (i) / info tooltips: phone par tap se khulte (3 sec), button par long press.
    * ✅ Account delete (deletion requested, admin ke 2 options): Keep account / Delete now (naam type), 14 din baad apne aap, client ko Cancel deletion popup. *(D-108)*

70f. ◐ Probid 30 Nov 17:51 (10 points)
    * ✅ YouTube video page khichne par atakta nahi: player sirf tap par banta, pehle thumbnail.
    * ✅ Body measurements: card (value + change + Next measurement line), simple sheet (boxes nahi), page table. Subtitles / descriptions har jagah normal weight + line height.
    * ✅ Meal ke har food par protein, carbs, fat (sirf kcal nahi).
    * ✅ Food This week card: chart + chune din ki details (kcal / P / C / F bars, meals logged). Image load par spinner har jagah.
    * ✅ Notification tap: read + seedha wo page, koi sheet nahi.
    * ✅ My activity tap: sheet me poori details (workout exercises / sets, meal foods / macros), koi page nahi khulta.
    * ✅ Water push 2 baar: 8 pm habit reminder me water bhi tha + purana FCM token rehta tha. Dono fix + tests. (Backend: deploy ke baad.)
    * ✅ Push + email: email HTML design + button, push rang / icon / same reminder replace, reminder texts. (Backend: deploy ke baad.)
    * ✅ Press depth: button halka, stat bahut kam, row mamuli, card bilkul nahi (poori app, Hover size se).
    * ✅ Tracker K: 63–66, 68 done; 67 preview check baaki.
    * ✅ M76 question types (builder + client + onboarding) aur M72 client toggles + Edit plan fix.
    * ✅ Question editor redesign (Probid 30 Nov raat): number / options compact, apna scale 1–10 / 0–10, Yes/No ke andar follow-ups, photo count + naam, measurements bina body fat + client cm/inch, date range / date of birth, phone code picker, Preview fix (tooltip tap bug poori app me), activity drawer spacing.
    * ✅ Probid 1 Dec: scale me alag "Other" (client apna jawab likhe); phone me saari countries ka searchable code (client bhi badal sake); preview aur client forms ek hi widgets se (number stepper/field, suggestion chips, measurements tiles, photo slots, client jaisa card).
    * ✅ Tracker P (circuit) D-100: builder + client plan editor me Add / Edit circuit, logger round by round, history / coach log by round.

### M. Admin Panel

71a. ✅ *(5 Dec: GIF URL + Credit fields added; baaki fields pehle se the)* Exercise form (admin round, Probid 30 Nov "yaad rakhna"): About / Quick guide me jo bhi dikhta hai sab admin exercise form se bhar sake: image / GIF / video / YouTube, body part, category, equipment, level, rest timer, steps, main + also works muscles, form cues, credit.

72. ✅ Client profile toggles aur plan editing *(30 Nov: Overview par "What X sees" card; plan se auto, coach on / off, "Follow plan" wapas auto; Weekly off = reminder bhi nahi; Water = gym water habit dena / band karna. Edit plan: header ke Assign plan drawer se "Duplicate current" / "Edit copy" ka event Plans tab khula na hone par kho jata tha; ab event rukta hai aur Plans tab khulta hai)*
    * Toggles: Daily check-in, Weekly check-in, Water habit.
    * Plan assign karne par plan se defaults. Admin client ke hisaab se override kar sake.
    * Client ko card ya habit tabhi dikhe jab uska toggle on ho.
    * Client profile se "Edit plan" kaam nahi kar raha tha (report). Verify, root cause, fix.
73. ✅ Client profile: workouts aur activity *(1 Dec: Workouts + Meals table me "Edited" badge; workout edit history har set / time purani → nayi, kisne, kab; meal ke har edit (portion, hatana, Undo, swap, option) ki audit row, day drawer me "Changes after logging" aur Activity feed me; cardio target vs BPM set par pehle se)*
    * Workout list: date, duration, volume, change hua to "Edited" badge.
    * Workout kholne par poori details, edit history, cardio target vs actual BPM.
    * Client ka har workout ya meal edit audit entry banaye: kisne, kya badla, purani value, nayi value, timestamp.
74. ✅ *(1 Dec: pehle Logs → Exercises tab bana tha; Probid ne usi din kaha tab/page nahi chahiye. Ab exercise drawer (D-99): plan, workout log aur builder se About · History · Charts · Records, app wala hi widget. Edit exercise drawer bhi naya: builder wala form (Sets/RPE stepper, rest wheels, lock, Tempo, Load, BPM, note) + Swap / Alternatives; program builder me modal ki jagah bhi yahi drawer)* Exercise history aur records: mobile ke History aur Records tabs client profile me, shared module se taaki numbers match.
75. ✅ Plan builder *(1 Dec: exercise rest / warm-up / drop / lock aur cardio BPM pehle se the; naya: har set ka apna rest + extra timer, library plan aur client profile plan edit dono me, logger me chalta hai)*
    * Rest timers: admin har exercise aur har set type (working, warm-up, drop) ke liye rest set kare. Plan ke har set ka apna timer ho sakta hai jo exercise default ko override kare. Admin set par extra timer jod sake (jaise drop ke baad doosra rest).
    * Cardio: admin har cardio exercise ka target BPM range set kare.
    * Verify: ye sab plan banate waqt aur client ke maujooda plan ko client profile se edit karte waqt bhi set ho, sirf global template me nahi.
75b. ✅ *(Probid 1 Dec, naya)* Rest day par coach exercise de sake (cardio, mobility), khali bhi chale. Probid ka card jawab: normal workout jaisa gina jaye (adherence, reminder, miss). *(D-92)*
75c. ✅ *(Probid 1 Dec, naya)* Mouse wheel se chips / tabs ki row left-right scroll ho (cursor row par), poori app me. Scrollbar kabhi row ke upar nahi, bagal me. Onboarding profile option ka naam badal sake (value wahi). Body fat % Progress tag se hata; Quick pick step aur Pick at least / up to ke hints. *(D-93)*
76. 🔧 Onboarding aur form builder *(form builder thread me kuch hissa chal raha; D-88 Progress tag ho chuka)*
    * ✅ *(30 Nov: text / options / help edit; jawab aa gaye to type lock; jawab wale option ko hatane / badalne par warning)* Publish ke baad edit: clients ke answer dene ke baad bhi admin question text, type, options edit kar sake. Purane answers stored aur linked rahein. Edit existing answers ko affect kare to warn karo.
    * ✅ *(30 Nov: har option card, upar / neeche, icon app ke set se, hint, None)* Options builder: options ek ek karke, har ek ka required title, optional subtitle/description, optional icon (choice questions).
    * ✅ *(30 Nov: Date + Phone naye types; jawab ke baad type lock)* Question types fixed. Admin sirf answer options add, edit, remove, reorder kare.
    * ✅ *(30 Nov: Yes aur No dono par follow-up)* Yes/No conditional logic: admin Yes aur No ke liye follow-up questions chune. Abhi toota hai, fix karo.
    * ✅ Selection par hint: option select hone par uska hint dikhe, client view jaisa.
    * ✅ *(30 Nov: preview me client ke hi widgets; onboarding ke sawal bhi builder ke order / subtitle / icon / hint se aate hain, extra sawal same cards me)* Admin preview answers client jaise dikhaye, pehle onboarding question ka layout bhi.
    * ✅ *(30 Nov: Number "Compare with": "5 kg to lose" line, rule any / less / more)* Dependent questions (jaise weight aur goal weight): numeric values numerically compare ("5 kg to lose"). Baaki types ke rules plan mode me propose karo.
    * ✅ *(30 Nov: Decimals on/off, Field ke liye max digits)* Number question type (check-in builder): do modes, Field ya Stepper, dono me optional min/max. Field: seedha entry, configurable max digits (jaise phone number ke liye 10). Stepper: range ke andar, type bhi ho sake.
    * ✅ *(30 Nov: badi screen par form builder me sirf sawal scroll; meal builder me meals scroll, right cards fixed)* Layout: question list scroll kare jabki left aur top navigation fixed. Meal builder me right side card fixed, meal-time cards scroll.
77. ✅ Activity feed *(30 Nov: row tap = detail drawer (Activity log + client profile Activity) server se `activity/<id>/`; workout = exercises + sets (kg × reps, time, BPM vs target), volume, effort; meal = foods, quantity, time, kcal / P-C-F (meal log ab feed me, ek meal ek din ek row); check-in = answers; change = purani → nayi value + kisne. "View client" sahi tab / log par kholta hai. Coach ka client edit ab har field ki alag row, purani → nayi aur editor ke naam ke saath)*
    * Item tap (workout, meal, check-in, admin/trainer change) = detail sheet: workout (exercises, sets, weights, reps, time, cardio BPM), meal (foods, quantities, meal time), daily check-in (answers, date), change (kya, purani se nayi value, kisne).
    * "View client" link relevant tab par client profile kholta hai.
    * Admin aur trainer ke changes log hon aur feed me editor ke naam ke saath dikhein.
78. ✅ Invite link: har trainer ka apna link (abhi sirf Aman ka dikhta hai). Client reassign hone par links follow karein. *(1 Dec, D-94: har trainer + Vimal ka main link apne aap, no end / no limit / Approvals; Vimal ke link se bina coach; trainer hatane par links naye trainer (ya Vimal) ko. Later 1 Dec: Vimal har link delete kar sakta hai, main bhi; main link sirf trainer add hone par banta hai)*
78b. ✅ Automation builder "Could not save · Not found" (automation server par na mile to nayi ban kar save) aur Emails & alerts channel tab badalne par debug error (box.dart:510) *(Probid 1 Dec)*
79. ✅ Nutrition (meal plan) *(1 Dec, D-93: calories / P / C / F foods se (har Save par), New plan me target nahi, builder me Edit targets / fibre nahi, water client profile se, cards barabar height + "+N", Clients card me har client ka din ka total, client profile → Water → Target)*
    * Create-plan modal: target field hatao. Targets added foods se calculate hon.
    * Har meal aur har din ke totals: calories, protein, carbs, fat.
    * "Client on this plan" card calculated totals dikhaye.
    * List cards equal height. Meal-time badges jitne fit hon utne, phir "+N".
    * Water target client profile par set ho aur client ke water card par dikhe.
80. ✅ *(5 Dec, D-110: plan / meal / habits / supplements / forms / package / profile ka change client app (Train, Home, Food, Habits, Check-ins, More) aur doosre staff ke client profile me turant reload; tests `test_reflect_80.py`)* Admin se client/trainer tak reflection: admin ya trainer ka koi bhi change (plan, rest timers, cardio range, habits, check-ins, nutrition, targets) client app aur trainer view me agle load ya live update par dikhe. Test se verify: admin me change, dono me check.

### N. Package ("Plan" tab ki jagah, admin me)

*(Probid 1 Dec, D-97: koi alag Packages page nahi; package client profile me hi banta hai, builder tab me workout editor jaisa khulta hai. Client ko plans sirf package se.)*

1. ✅ "Plan" tab ka naam "Package" (client profile tab + pehla segment "Package"; header "New package").
2. ✅ Package me bundle: meal plan, workout plan, habits, supplements. Assign sirf package se *(library ke "Assign to clients" chhupe; khali slot me "Add to package" / "New package"; package ke andar plan edit / replace ho sakta hai)*.
3. ✅ Package ki duration: 4 / 12 / 26 weeks ya Custom (1–52). Package lamba ho to client ke workout plan me utne weeks, extra weeks khali.
4. ✅ Status flow: Draft → Scheduled → Active → Ending soon (15 din) → Completed. Ek time par ek Active; agla Draft, aakhri 15 din me Schedule (purana khatam hote hi agle din se).
5. ✅ Start date se hi services shuru (meals, workouts, habits, supplements); package apna date range dikhata hai.
6. ✅ Builder me: start date, "Notify client" ("Your plan starts on {date}"), service type, price, amount paid + payment date (sirf record), note.
7. ✅ Expiry alerts 15 / 10 / 5 din (Team alerts → "Package ending"); 10 din se At risk ("Package ends in N days") Clients + Dashboard + profile me.
8. ✅ Client ko package ke plans aur habits sirf start date se. Client app: Profile / My account me "My package" card (naam, type, week N of M, dates, days left, kya milta hai, agla package, purane); More me "My package" row; Home par "Your plan starts on …".
9. ✅ Migration: maujooda plans apne aap Active package me convert (`packages 0002`); report `python manage.py packages_report`.
10. ✅ (Probid 2 Dec) Package hamesha Monday se; naya default agle Monday se, picker me sirf Monday. *(D-101)*
11. ✅ (Probid 2 Dec) Plans sirf package builder me badlein: Edit package = builder (modal nahi), plan tabs ⋯ "Change in package" / "Add to package", assign drawer nahi; running package me "was X → now Y". *(D-101)*
12. ✅ (Probid 2 Dec) "Made from past plans" info hatana; info sirf jahan zaroori. *(D-101)*
13. ✅ (Probid 2 Dec) Builder me plan list search ke saath (dropdown nahi), list ki height theek. *(D-101)*
14. ✅ (Probid 2 Dec) Client profile History me package: kaunsa package kab se kab tak. *(D-101)*
15. ✅ (Probid 2 Dec) Progress tab: chart par Weight / Body fat / Waist … chips. *(D-102)*
16. ✅ (Probid 2 Dec) Exercise page: video upar, How to / Form cues / Muscles ek page par (option b). *(D-102)*
17. ✅ (Probid 2 Dec) Workout logger: client exercise order badle + save; Core / Superset / Pre-workout / Circuit groups, group ke andar reorder. *(D-103)*
18. ✅ (Probid 2 Dec) Help & support: gym time / email / phone / WhatsApp admin Settings se edit. *(D-103)*
19. ✅ (Probid 2 Dec) Automation ek-page builder (date + time picker, steps nahi) + Emails & alerts simple list. *(D-104)*
24. ✅ (Probid 2 Dec) Units & preferences wapas + client ke units pure app me (charts, exercises, logs, workouts, Progress, check-ins, water, setup); Week starts on hataya. *(D-105)*
25. ✅ (Probid 2 Dec) Client profile par Book session button (coach + admin): Coaching card + ⋯ menu, Calendar wala New session drawer client pehle se chuna hua.
26. ✅ (Probid 2 Dec) Client web pages: sab pages ek jaisi width (main 1080, andar ke 760, beech me), header ek jaisa, Compare weeks cards chhote. *(D-106)*
20. ✅ (Probid 2 Dec) Light / Dark theme + brand colour (park se bahar). Part 1 ✅: client dark (Light / Dark / Like my phone), log-in pages phone ke hisaab se, brand colour client + staff dono me. *(D-107)* Part 2 ✅: coach / admin dark mode (My profile → Account → Appearance).
21. ✅ (Probid 2 Dec) Web debug console me red errors (ERR_INSUFFICIENT_RESOURCES) → Flutter loader issue, `app/tool/web_debug.bat`. *(D-103)*
22. ✅ (Probid 2 Dec) Web par keyboard se app chale: Tab / Enter / Space / Esc. *(D-103)*
23. ✅ (Probid 2 Dec) Reorder modal / sheet flat: card jaisa nahi, andar left-right padding nahi. *(D-103)*

### O. Custom Notification (client profile)

1. ✅ Client profile me "Send notification" *(Probid 1 Dec: tab nahi, button + modal; bell button, phone par ⋯ me — D-95)*.
2. ✅ Admin/trainer title aur message likh ke us specific client ko bheje *(Push / In-app)*.
3. ✅ Pehle bheji notifications ki list (date, title, message) *(modal me "Sent before")*.
4. ✅ Clients list page par bhi Send notification: All clients ya Pick clients *(trainer ke liye sirf uske clients)*.

### P. Circuit Exercise Type

1. ✅ Exercise type options me Cardio ke saath "Circuit". *(Add exercise ke saath "Add circuit" button + day ⋯; D-100)*
2. ✅ Admin plan builder me circuit banaye: *(Add / Edit circuit drawer; client profile plan editor me bhi)*
   * Circuit name aur exercises ki ordered list.
   * Har exercise: target reps (ya duration) aur optional target weight.
   * Rounds ki ginti.
   * Exercises ke beech rest (default 0) aur rounds ke beech rest.
3. ✅ Client logger: *(ROUND 1, 2 … card, auto round done + toast, rest sheet, + ADD ROUND)*
   * Circuit ek grouped card me, andar exercises ki list.
   * Client har exercise, har round ke reps/weight (ya duration) log kare.
   * Round ke saare exercises tick hone par round apne aap complete.
   * "+ Add round" extra round jodta hai.
   * Har round ke baad (aur set ho to exercises ke beech) rest timer apne aap, existing rest sheet se.
4. ✅ Volume: circuit ke weight wale exercises ka weight x reps volume me. Bodyweight aur duration-only nahi.
5. ✅ Time: circuit time workout timer ke neeche, per round track. *("Round 2 · 0:45" clock ke neeche, round line par time)*
6. ✅ History aur admin: rounds, har round me har exercise ke reps/weight, planned vs actual rest.
7. ✅ Is file ke Strong-style rules ke saath chale (Previous column, rest timers, finished workout edit). *(finished workout edit me circuit ke exercises normal exercise ki tarah, set by set)*

### Q. Workout Plan: Weeks, Swap, Copy (Admin)

1. ✅ Week-wise view aur edit: workout plan dekhte ya edit karte waqt admin har week alag dekhe aur koi bhi week edit kare. Global template aur client ke apne plan (client profile se) dono me. *(client plan edit me W pills + "Carry to later weeks" — D-96)*
2. ✅ Past plans se import: admin past workout plans se exercises chun ke current plan ya week me jod sake. *(day ⋯ / "Import from a plan")*
3. ✅ Swap days *(Probid 1 Dec: admin, coach aur client sab; client Train → ⋯ → Swap day, aaj ko baad wale din se)*. Sirf current week, plan same, Undo, activity log + profile me dikhe.
4. ✅ Copy week: "Copy week to..." koi bhi weeks / All later weeks / new week, overwrite se pehle confirmation, Undo.
5. ✅ Exercise alternatives (Probid 1 Dec, max 4): builder + client plan edit me add; logger me Skip → "Do X instead" (food swap jaisa).

### R. Check-in Builder: Admin/Trainer jo client dekhta hai wo banate hain

1. ✅ Admin aur trainer weekly aur daily check-in ke sawal, client jitne question types aaj dekhta hai un sab se bana sake.
2. ✅ Weekly check-in ka hardcoded aakhri sawal hatao. Saare sawal sirf builder se. Zaroorat ho to admin normal sawal ki tarah jode.
3. ✅ Number question: Field ya Stepper (dono optional min/max ke saath). Stepper mode me beech ki value editable text field.
4. ✅ Quick pick (jaise weight) *(builder me on/off + step; weight question me last weigh-in se, baaki me client ke pichhle jawab se)*: Number question ki setting. On ho to client ki last logged value ke aas-paas chips (jaise last 72.4 kg to 72.0, 72.2, 72.4, 72.6, 72.8). Admin on/off kare aur step set kare (jaise 0.2 kg). Client chip tap kare ya alag value type kare.
5. ◐ *(Probid 2 Nov: style ka option nahi, question ke hisaab se apne aap; subtitle ✅; option ka icon baaki)* Single/multiple choice display style, admin har sawal par chune:
   * Cards: bade boxes jisme title, subtitle aur icon.
   * List/Chips: compact.
   * Default compact jab options me subtitle ya icon na ho.
6. ✅ *(weekly; builder ka toggle pehle se tha)* Choice questions par "Allow Other" toggle. "Other" text field kholta hai aur type kiya text save hota hai.
7. ✅ Body measurements question type *(cm/in unit, har row Required)*
   * Admin chune kaun si measurements dikhein (chest, waist, hips, etc.), unit, aur har field required ya optional.
   * Client ek card me dekhe.
8. ✅ Photos question type
   * Admin photo slots set kare (front, side, back) aur required ya optional.
   * Admin "No photos this week" checkbox on/off kar sake.
9. ✅ *(30 Nov / 1 Dec: preview client wale widgets se)* Admin preview har sawal bilkul waisa dikhaye jaisa client dekhta hai.

### S. Nutrition Additions

1. ✅ Plan foods ka default portion: trainer ne jo diya (jaise 120 g), food ka apna default serving nahi. Log, Edit portion aur Mark as eaten me. Real numbers se test (assign 120 g, default 120 g dikhe). *(swapped food ka Planned aur Set to default coach ke portion par, `491587e`. Log aur Mark as eaten me bhi 120 g wala test dobara dekhna.)*
2. ✅ "Something else" food (Log Food page se add hone wala off-plan food jaisa hi):
   * "Ate it" option details ke saath.
   * Edit portion.
   * Rows meal ke andar ke foods jaisi line-wise list (stacked cards nahi). *(`4095a7d`)*
3. ✅ Photos: Mark as eaten se pehle client ek ke baad ek kai images same card me add kar sake (4 tak, har ek remove ho sakti hai). *(push ho gaya)*

4. ✅ Meal plan ek hafta (Probid 1 Dec, D-98): Mon–Sun din, Apply to every day, Copy day to…, Copy meal to…, library builder aur client profile dono me; client ko us din ke meals.

### T. History page (Probid 3 Nov, sabse last me)

1. ✅ *(5 Dec: Probid ne sheet ki jagah poore page bole — workout / meals / check-in page, baaki sheet)* History page par har cheez ka saaf sheet preview. Tap karne par bottom sheet me poori detail (jaise Food ka "Preview this meal"):
   * Meals: foods, portions, macros, photos.
   * Workout: exercises, sets, volume, time.
   * Supplements aur habits: kya kiya, kab, kitna.

### U. Probid 5 Dec list (D-109)

1. ✅ Logger: rest timer set ke neeche inline (rest text wali jagah), sheet nahi. *(shaam: Strong jaisa, rest line hi time box + keypad)*
2. ✅ Progress → All history: meal / workout / check-in poore page (Food day page, Workout history page, naya Check-in page; Newer / Older nahi, jawab card box ke bina).
3. ✅ Privacy + Terms ek page (sheet nahi), admin Settings → General se edit. Theme toggle More page par sab roles me. 6 Dec: Privacy/Terms page par card nahi, white background (Probid).
4. ✅ Check-in: sleep pills sahi dikhte (grid), question card ke upar right me chuna hua option nahi.
5. ✅ Logger keypad: + / − hataye; tap = cursor end; double tap = select all; naya backspace icon.
6. ✅ Logger sets se RPE hataya.
7. ✅ Reorder bina sheet: exercise naam long press → naam ki list, upar-neeche karke chhodo. Sets reorder hataya (Probid shaam). ADD EXERCISES page ke bottom me, last exercise ke neeche line nahi.
8. ✅ Is hafte ka koi bhi din edit / log; Monday ko sirf kal (Sunday). Log me dikhe kis din add / edit hua ("Added Thu 4 Dec").
9. ❓ Message me sirf "9." aaya tha (Probid 5 Dec raat: "kesa msg tha"). Kuch yaad aaye to Probid bhejega.
10. ✅ (3 Dec open list) Settings → Regional se "Week starts on" hataya.
11. ✅ (3 Dec open list) Automation me Package starts / Package ends trigger; Renewal reminder + Packages messages wapas.
12. ✅ (3 Dec open list) Privacy text admin edit (item 3); Help & support (WhatsApp, hours, phone, email) aur About pehle se Settings se aate hain.
13. ✅ (5 Dec raat) Choice sawal ke options hamesha pills ki grid (sleep jaise), lambi list nahi; lambe text 2 a row.
14. ✅ (5 Dec raat) Edit / Log workout page aur web logger par bhi rest line hi time box (keyboard se, "130" = 1:30).
15. ✅ (5 Dec raat) Train strip: day name date ke saath, Food strip jaisa (jaisa abhi hai wahi rakhna).

---

## Incomplete notes (aapka input chahiye)

* ❓ **Completed item 12:** khali chhod diya tha. Kya likhna tha?
* ❓ **Remaining Nutrition item 4:** "jab hum food ko..." par sentence kat gaya tha. Poora sentence bhejo. (Abhi: ek food ya poora meal skip par confirmation maana hai.)
* ❓ **Remaining Nutrition item 10:** khali chhod diya tha (Water card ka point likha hai, par numbering me 10 ke baad kuch khali tha?). Kuch aur add karna ho to batao.
* ✅ **Train strip (Completed 11):** Probid 5 Dec: day name date ke saath, Food strip jaisa (abhi jaisa hai wahi).

## Code se cross-check (2026-11-02)
Remaining me ye pehle se (aadha) code me mila:
- A5 / S2: off-plan rows, Ate it, Edit portion (`4095a7d`).
- S1: swapped food ka portion coach wala (`491587e`).
- Item 13: crash fix hua (`04f8c8c`), UI polish baaki.
- Item 27, 28: Home sent card aur weekly list/same-day edit (`fed2bf5`).
- Item 67: onboarding images ka `.env` fix (Completed 1).

Remaining me ye **abhi code me nahi** hai (`bpm`, `Circuit`, `Swap days`, `Send notification`, `Ending soon`, `Preview this meal`, `quick_pick` ke liye grep khali):
- Cardio abhi bhi `distance_km` rakhta hai (item 42).
- Rest timer sirf exercise ka `default_rest_seconds` / set ka `rest_seconds`; per-type, per-set, actual rest nahi (G).
- ~~Copy week sirf N → N+1 (Q4).~~ Done 1 Dec (D-96).
- Invite link per trainer (`is_main`) nahi (item 78).
- Packages D-55 se hidden hain, naya Package spec bana nahi (N).

### V. Store readiness (Probid 6 Dec, D-111)

1. ✅ Android: gallery permission hatayi (photo picker), release signing `key.properties` se.
2. ✅ Public "Delete your account" page (`/legal/delete-account`); trainer "Ask to delete my account".
3. ✅ iOS Info.plist: encryption flag, iPhone portrait. iPhone back swipe (Cupertino page).
4. ✅ Android predictive back on; text size 1.3x tak; switch / tab par haptic; About me Gym visual licence.
5. ⬜ Phone par test: Android back gesture, photo picker, haptics; iPhone swipe (Monday iOS test).
6. ⬜ iOS: push (APNs), GoogleService-Info.plist, privacy manifest, Live Activity (Mac + paid account chahiye).
7. ✅ *(11 Dec)* Android themed icon (TWV letters), sirf ank wale field par number pad apne aap.
8. ✅ *(11 Dec)* Signup par "I am 18 or older" (Probid ne 16 ya 18 poocha, sifarish 18; final jawab baaki). iPad + iPhone dono (Probid). ❓ Play account personal ya organization.
11. ✅ *(11 Dec)* Client app aur login / signup pages ka background white (Probid: "sab pages me aisa hi").
10. ✅ *(11 Dec)* iOS privacy manifest, remote-notification background mode; push entitlement file taiyaar par on nahi (paid account chahiye).
9. ⬜ Probid: Play Console / Apple account, keystore, store listing, forms (Data safety, Health apps, foreground service video), demo logins.

### W. Live state + offline + Replace + splash (Probid 7 Dec, D-112)
1. ✅ Kuch bhi log / change ho (client, coach, admin): Home, Food, Progress, Habits, Check-ins, Train turant update; coach / admin client profile live.
2. ✅ Save fail: "not saved" bar + Retry / Discard + toast + phone notification; kabhi "logged" nahi jab save nahi hua (offline par "Saved offline").
3. ✅ Food "Opens at 4:30 pm" lock hataya, koi bhi meal kabhi bhi.
4. ✅ Food: Skip + "Replace with another food" (skip + naya food ek save me).
5. ✅ Offline: food, water, workout, check-in, habits phone par save; "Saved offline" bar (aaj / kal) + badge; net aate hi sync.
6. ✅ Bug fix: cache se khule page par "Ate this" read-only error se chupchap fail.
7. ✅ Start splash: logo + loading ring + text, smooth fade.
8. ⬜ Phone par test (Android notification, offline airplane mode); splash text Probid confirm kare.

### X. Missed workout baad me + Swap button + Management text (Vimal / Probid 9 Dec, D-113)
1. ✅ Is hafte ka chhoota workout aaj karo ("Start today"): log aaj ki date par, planned din done gina jaata hai.
2. ✅ Rest day nahi khiskta; pichhle hafte ka nahi; purana "Log for <day>" bhi rahe.
3. ✅ Swap day ⋯ se nikal kar aaj ke card par Start workout ke saath.
4. ✅ "Contact the gym" → "Contact to the Management".
5. ⬜ Phone par test.
6. ✅ (15 Dec) "Contact to the Management" → "Contact Management" (client Help & support, login Need help?, More row). Naya APK chahiye.
7. ✅ (15 Dec) Staff My activity: row tap = detail drawer (login = small sheet). PC par analyze + test baaki.
8. ✅ (15 Dec) Client My activity sheet: icon + summary line + Details list. PC par check baaki.

### Y. Flexible week + Remaining + admin This week (Probid 9 Dec, D-114)
1. ✅ Is hafte ka koi bhi workout (aage / peeche) aaj "Start as today"; aaj ka "Start today".
2. ✅ Ek din ek workout; sirf complete hone par badle.
3. ✅ Remaining page (History ke paas) list + Start as today.
4. ✅ Jis din ka workout doosre din hua, uska card khali + message ("Wednesday ko kiya").
5. ✅ Swap day client se hataya.
6. ✅ Admin / coach: Package → Workout "This week" (har date, Remaining, Moved), Logs "For Thu".
7. ⬜ Phone par test.

### Z. Train page naya design: week list (Probid 9 Dec, D-115)
1. ✅ 3 naye design (A Focus, B Week list, C Ring and tabs); Probid ne B chuna.
2. ✅ Phone Train page: week line + har date ki row, din tap par card khule.
3. ✅ Khula card black nahi (white + blue border); rate simple line; details saaf.
4. ✅ Smooth open + page card par aa jaye.
5. ✅ Purana week strip layout code me rakha (`_weekListLayout`).
5a. ✅ Week list bina left right margin (`_weekListEdge`).
5b. ✅ "Log for Tue" button hataya, sirf Start as today.
5c. ✅ History ke paas ⋮: Layout 1 / Layout 2, phone me save (database nahi).
5d. ✅ Card ka blue button chhota, right side.
5e. ✅ Din badalne par smooth fold animation (purana band, naya saath me khule).
5f. ✅ Rest days alag alag row (Fri, Sat, Sun), group nahi (10 Dec).
5g. ✅ Border aur left right margin wapas (10 Dec).
5h. ✅ Animation ek hi motion me: khulte card me pehle halki lines, spinner nahi (10 Dec).
5i. ✅ Row khud poori border ke saath expand hoti hai (kata card / ghost / halki lines nahi) (10 Dec).
5j. ✅ ⋮ par chhota dropdown (sheet nahi): Layout 1 / Layout 2 (10 Dec).
5k. ✅ Plan na ho to "No workout plan yet" card; "workouts done" line nahi; Remaining band (10 Dec).
5l. ✅ Bina plan: Layout 2 me 3 khali dhundli rows + message; Layout 1 me bina border ka halka (50%) card (10 Dec).
6. ⬜ Phone par test; Probid ka final OK.

### AA. Week strip dial jaisi (Probid 10 Dec, D-116)
1. ✅ Home, Food, Train (Layout 1) phone strip: card nahi, border / margin nahi, kinare tak.
2. ✅ Chuna hua din kaale gol me; left right kinare halke dhundle.
3. ⬜ Probid ka OK design par; phone par test.
4. ✅ Strip ke peeche white patti.
5. ✅ Train ke upar weeks nahi, sirf plan ka naam.
6. ✅ Train Layout 1 ka din wala card behtar (tags, "You need").
7. ✅ Theme option "System" (client, trainer, admin).
8. ✅ Strip: upar niche ki line hatayi, white halka, kinaro par dhundla.

### AB. My profile Appearance (Probid 10 Dec)
1. ✅ Appearance card Account se Overview tab me.
2. ✅ "Like my phone" ki jagah "System" (sab jagah).

### AC. Home sudhar (Probid 10 Dec)
1. ✅ Illustration bada.
2. ✅ Scroll par blue hero app bar ban jaye, wapas aane par pehle jaisa.
3. ✅ Bina plan card: grey hataya, "Starts <din>" accha dikhe.
4. ✅ Week strip: upar niche blur, zyada white. Train bina plan: sirf yahi week.
5. ✅ Train Layout 2 bina plan: skeleton rows.
6. ✅ Home hero chhota; sirf time wali greeting; workout naam, "x of y done", "Week of" hataye.
7. ✅ Home no plan card se date hatayi.
8. ✅ Train Layout 1 bina plan: skeleton placeholder par message.
9. ✅ Week strip: white zyada, gol, blur sirf kinare par.
10. ✅ Week strip final: seedhi white patti, left right dhundla, upar niche halka blur (gol nahi).
11. ✅ Train bina plan: message skeleton ke upar alag jagah.
12. ✅ Food "This week" bars behtar.

### AD. Report a problem, sada message, shadow card (Probid 11 Dec, D-117)
1. ✅ Client pages ka ground white.
2. ✅ Rest day message: grey box nahi, gol icon + bold line; rest day head halka violet.
3. ✅ Rest day par exercise ho to "Rest day workout" card.
4. ✅ Not saved sheet me "Report this": sirf wahi errors, note, photo.
5. ✅ More me "Report a problem" row (category radio rows, pill nahi).
6. ✅ Admin ko bell + detail wala email (login email par).
7. ✅ Train Layout 2 ka khula din aur Layout 1 ka din card: sirf shadow.
8. ✅ Layout 1 card me Missed / Done / Session sada line, box nahi.
9. ✅ Coach note: avatar + naam, phone par usi card ke andar sabse neeche.
10. ⬜ Admin me reports ki list ka page; trainer / admin app se report.
11. ⬜ Phone par test.

### AE. Coach: swap, toggles, water, import (Probid 11 Dec, D-118)
1. ✅ Swap days: is week ya aage ke week (8 week tak).
2. ✅ Swap sheet me "First day" / "Swap with" box: abhi kya hai, swap ke baad kya hoga.
3. ✅ "Carry to later weeks" samjhaya (badla nahi).
4. ✅ Import from a plan: client ke apne plan pehle, phir Library.
5. ✅ This week card me loading.
6. ✅ "What client sees" toggle par confirmation.
7. ✅ Naye client par Daily / Weekly check-in default off.
8. ✅ Water target me ml / L.
9. ⬜ In admin sheets ko phone width par check karna.

### AF. Vimal ka video: branding + automation (Probid 12 Dec, D-119)
1. ✅ Brand colour phone app me bhi turant (Apply par sab khule apps, app wapas khulne par bhi).
2. ✅ Default theme (Light / Dark) sab par jo apna theme nahi chuna: client, trainer, admin; web aur phone.
3. ✅ Automation time 10:15 / 10:35 jaisa koi bhi minute (dikhe bhi, 5 min ke andar jaye).
4. ✅ New automation me "Use a saved message" (banaya hua template chunna).
5. ✅ Template me ek hi text sab channel (Push, Email, WhatsApp, In-app); chahiye to alag.
6. ✅ Recipients: All trainers, Clients and trainers, Pick people me clients + trainers dono naam ke saath.
7. ✅ {{gym_name}} = Settings wala gym naam.
8. ⬜ Phone APK (live) par branding test, deploy ke baad. (Deploy ho gaya 13 Dec; APK Probid ke PC par banana hai.)
21. ✅ Live deploy (working → develop, 13 Dec).
10. ✅ Email template Train With Vimal design me (asli email + preview).
11. ✅ Dark theme me toast title dikhe; peele / brown dark boxes neutral.
12. ✅ Desktop: Pick people list right side, In plain words ke neeche.
13. ✅ Email coach ke message jaisa, simple; colour Branding se apne aap.
14. ✅ Email me picture (template + automation).
15. ✅ Pick people card: padding, filter, Select all.
16. ⬜ Push / in-app me bhi picture (abhi sirf email).
17. ✅ Email naya simple design: upar naam / top border / heading row hata diya, coach sign-off neeche.
18. ✅ Pick people rows ki height kam (44 px).
19. ✅ Email footer: logo + naam, links rounded buttons, chhoti "this link" line; role me "Online" nahi.
20. ✅ Footer: logo + naam ek line me; Instagram / Website icon wale tiles, icon ke baad naam (website = "Train With Vimal").
9. ⬜ Flutter debug mode me check (Probid ke PC par).

### AG. Settings + Activity log (Probid 13 Dec, D-120)
1. ✅ Branding: Default theme ke bagal admin ki "Your appearance"; My profile → Overview se hata.
2. ✅ Branding: set logo (TWV) dikhe, initials nahi.
3. ✅ App me kahin "gym" word nahi (Business profile, Business name, Working hours, coaching team, in person, master templates).
4. ✅ Regional & defaults chhota card, Privacy & terms ke neeche.
5. ✅ Roles & access: Open trainers / Open clients title ke right; teeno cards same height.
6. ✅ Card ke andar grey box me text nahi (FmNote, Integrations note, Activity drawer).
7. ✅ Edit my details: har field me placeholder.
8. ✅ Activity log: baaki pages jitni width, Export hataya, page numbers (View more nahi).
9. ✅ Activity row + drawer saaf words: branding pehle → baad colour, preferences kaun si field, workout sets / time / volume; When / By / From tiles nahi.
10. ✅ Dashboard Recent activity: tooltip sirf cut text par; tap par wahi drawer (admin + trainer).
11. ⬜ Check-in rows ki line (abhi sirf naam), agar Probid chahe.

### AH. Vimal ka video 2: notification (Probid 14 Dec, D-121)
1. ✅ Bug 8: "Once" automation (2:10, Riya, Push + In-app) nahi aayi. Time badalne par ab dobara jaati hai; late poll par bhi ghante ke andar.
2. ✅ Save ke baad list me turant dikhe (automation aur har list page).
3. ✅ Live par deploy ke baad test: worker + beat crash ho rahe the (`packaging` missing) → fix 65c3960 live; automation aayi.
4. ✅ 5:43 wala 5:45 par aaya: automation check ab har minute (pehle har 5 minute).
5. ✅ Client Notifications: automation message tap par neeche sheet ("Mark as unread") ab nahi khulti; sirf read hota hai (pura text row me hai).
7. ✅ "hello{{first_name}" (ek closing bracket) raw text me gaya: ab ek ya do bracket dono se naam bhar jaata hai (server + preview).
8. ⏸ Notification me picture: bana hua hai (list preview, tap full screen, push picture) par Probid 15 Dec: abhi nahi dikhana. Switch OFF: server `NOTIFICATION_PICTURES` + app `kNoticePictures`. Jab Probid bole, dono true.
6. ✅ Live log: workout reminder crash (`combine() ... not str`) jab client ne Reminders kabhi save nahi kiye.

### AI. Activity me automation lines (Probid 15 Dec)
1. ✅ Dashboard Recent activity me automation ki lines (created / on / off) nahi; sirf Activity log me.
2. ✅ "Save and keep on" har baar "turned on" nahi likhta: sirf asli on/off par ek line. Turn off bhi ab log hota hai.
3. ✅ Automation ka naam quotes me ("de" kata hua nahi lagta); lamba text "…" + tooltip (pehle se).
4. ✅ Drawer: Automation section (Name, Status now, Sends, Who gets it, Channels, Title, Message).
5. ✅ Client profile → Package → Past packages: row tap par modal ki jagah usi tab me builder khulta hai. Pehle sirf dekhna (fields locked, "Plans in this package" + "Plan changes" was → now). Edit button dabane par hi name, price, service type, payment, note badal sakte hain; plans / weeks nahi (Probid 15 Dec).
6. ✅ Phone tests (Probid 15 Dec): Android notification, offline (airplane mode) + sync, back gesture.

### AJ. iOS Live Activity + home-screen widgets (Probid 18 Dec)
1. ⬜ *(18 Dec: code bana, D-123; Mac par Xcode se WorkoutLive target jodna + iPhone test baaki)* iOS Live Activity: workout chalte waqt lock screen + Dynamic Island par clock, exercise, set line, rest countdown; "Complete set" button; tap = logger; Finish / Cancel par hat jaaye. Android ongoing notification (F34) jaisa hi. Mac + Xcode chahiye.
2. ⬜ *(21 Dec: Android ke 4 widgets bane — Today, Water + Log water popup, Workout, Food; board OK; backend `me/widget/` + widget key; phone test baaki)* Android home-screen widget (Probid 18 Dec: "widgets wala ok"; 20 Dec "widgets banane hai"; 21 Dec Food add, +250 ml ki jagah popup, popup me keyboard se type).
3. ⬜ *(21 Dec: iPhone ke 4 widgets ka code bana — TwvWidgets.swift, App Group, twvwidget link; Mac par Xcode steps D-125 me; paid Apple account chahiye App Group ke liye; test baaki)* Apple (iPhone) home-screen widget.
4. ✅ *(25 Dec, code bana; phone test baaki)* Workout widget me zyada detail (exercises + sets, kitne sets hue, pichhli baar, 6 tak, baaki "+N more") aur dark phone par widget ka rang halka (Probid 25 Dec, board OK).

### AK. Food history + My Package (Probid 19 Dec, video + list)
1. ✅ Food history din ka page: "Other food" me meal ke apne foods dobara nahi aate. Meal card me us meal ka sab kuch (plan ke foods asli portion ke saath, swap "in place of", meal me add kiya extra / off-plan). Other food = sirf Other time wale ya jo kisi meal ke naam me nahi.
2. ✅ Food history list: jis din plan tha par log nahi kiya wo din bhi dikhta hai, sirf "Nothing logged" (koi count, kcal, bar nahi). Kcal / protein sirf jis din khana log hua. Khatam ho chuke plan ke din bhi (us din ka plan, us weekday ke meals, us plan ka target). Plan khatam hone ke baad ke khali din nahi dikhte.
3. ✅ Home: plan assign hai par baad me start hoga to "Plan not assigned yet" nahi, "Your plan starts <date>" (workout card + Food card). Package chal raha ho par workout plan khatam ho gaya ho tab bhi agla start dikhe.
4. ✅ My Package naya page (More → My package, /package): Current / Upcoming / Past (Show more); package tap = detail (Workout, Meal plan, Supplements, Habits, plan changes); Workout = week chips, har din ke exercises, Done / Missed, us week me kya badla (pichhle week se); Meal = meals + portion + kcal, coach ne us week kya badla. Probid ka OK 19 Dec (D-124).
5. ✅ Admin / coach: client profile → Package me current, past aur upcoming package ke "Week by week" (drawer me wahi page jo client dekhta hai).
6. ✅ Upcoming package ka workout + meal plan client start se pehle dekh sakta hai (log nahi). Probid: koi switch nahi, hamesha dikhe (pehle bana "Show to client before start" switch hata diya).
7. ✅ Train / Food page par bhi "Your plan starts <date>" + "<package> is assigned. Your workouts / meals show here from <day>."
8. ✅ Probid: plan / package complete, expire ya end, kuch bhi ho, My package → Past me hamesha dikhta hai (plans week by week ke saath).
9. ✅ Probid (19 Dec): package / plan khatam, stop ya expire ho to daily / weekly check-in band. Ab check-in sirf jab plan chal raha ho; coach ne switch ON kiya ho tab bhi. "What <client> sees" me likha hai kab start hoga ("Starts with her plan on Mon 8 Feb").
10. ✅ Sawal ka jawab: naya package hamesha Monday se start hota hai (D-101), 21 Dec (Monday) wala tab se Train / Food me.
11. ✅ Package workout: har exercise tap = exercise page (About / History / Charts / Records); done din par "What you did" (har exercise ke sets, kg × reps).
12. ✅ Week chips: kata hua chip nahi; pichhla week poora dikhta hai, tap kiya chip beech me aata hai.
13. ✅ Admin client profile → Package: Up next / Past packages ke cards ache (icon, plans) + ek "View package" button → drawer: Workout · Meal plan · Check-ins (us package ke weekly / daily check-ins, tap = jawab).
14. ✅ Home no plan: "No current plan" (kuch assign nahi) ya "Your plan starts from <date>" + My package button; package naam / "Assigned by" nahi. Train / Food bhi "Your plan starts from".
15. ✅ Food history: upar calories / protein bina card / box ke.
16. ✅ Package workout: accordion smooth, title ke neeche sirf "3 months (13 weeks)", "Same as week" / "No change" lines nahi, rest day note saaf ("On this rest day"), done din par har exercise ke neeche kiye sets (ek list), neeche ek "Full workout · 55 min · 16 sets" line; plan me nahi tha to "Added".
17. ✅ Probid 20 Dec: done din ki exercise list congested thi: ab har exercise number + naam + plan line + note alag line, sets alag green chips me, beech me line. Phir Probid: "itna bada nahi" → size thoda kam (beech ka). 21 Dec: open din lamba ho raha tha → har exercise EK line: naam + "4 sets · best 20 kg × 10" (done) / plan line; saare sets exercise page ya "Full workout" me. Khule din par hover grey nahi.
18. ✅ Probid 21 Dec: food history me bina log wale din ke andar bhi koi count nahi (water "0 L of 3 L" bhi nahi).

### AL. Train: bache exercises baad me (Probid 23 Dec, voice note, D-129)
1. ✅ Edit workout me na kiye exercises nahi dikhte the: ab "REMAINING · n EXERCISES" label line (sirf jab bache hon) + Log now; baad me logged hisse "LOGGED LATER" me Edit ke saath.
2. ✅ Din ke card par na kiye exercises bhi dikhte the: ab kiye hue par ✓, bache hue "REMAINING" line ke neeche Log now ke saath; baad me kiye to "Done Wed".
3. ✅ Card ki exercise row ke aakhir me ? icon, tap = exercise detail page.
4. ✅ Remaining me Tuesday ka "Start as today" Monday ka workout dikhata tha: ab us din ka apna workout.
5. ✅ Bache exercises baad me edit ho sakein (apna Edit page).
6. ✅ Bache exercises ka log alag: jis din kiye usi date par apna log (sirf wahi exercises), pehla log waisa hi; History me "Remaining" tag, coach ko "Remaining exercises" badge. "Ek din ek workout" me nahi ginta, sirf isi hafte tak (Probid OK).
7. ✅ App restart ke baad Log now wala hissa poora aaj ka plan dikhata tha: ab apne hi bache exercises (24–25 Dec, phone test).
8. ✅ "13th workout" me baad wala hissa gina jaata tha: ab nahi; finish par "Remaining exercises of <din> done".
9. ✅ Doosre din ka workout chalte waqt aaj ka card "Continue workout · 0 of 4" dikhata tha: ab nahi, Start today band.
10. ✅ Home Check-ins card aaj ka daily bhejne ke baad gayab ho jaata tha: ab din bhar rehta hai, sirf kal wala jaata hai (Probid 25 Dec).
11. ✅ Check-ins page ek send par 5–6 baar reload hota tha: ab ek saath (debounce).
12. ✅ Widgets: Workout / Food widget "Can't load widget" (<View>), band app me widget tap Home kholta tha: dono theek.
13. ✅ Dead Bug: finish page "BW+121.25", logger "BW+121.3": ab dono same; purana adha bhara set (55 kg, reps khaali) +LB box me grey value ban kar har set me save hota tha: ab sirf reps wale set se.
14. ✅ Finish page simple (Probid 26 Dec): chhota tick, ek card me numbers + best sets, ek card me effort + note, chhote gol quick notes.
15. ✅ Logger se "STRENGTH · 1 exercise  ⠿ Reorder" line hati (Probid 26 Dec): exercise naam par long press ya ⋯ → Reorder exercises.
16. ✅ Goblet Squat "11/14 sets": weight wale exercise me LB khaali ho to Complete unfinished sets unhe save nahi karta; ab Finish sheet saaf likhta hai "<exercise> has no weight, so its 3 sets are not saved. Type the weight to count them." (Probid 27 Dec "haan").
17. ✅ Board ClientWorkout / ClientWorkoutWeb: nayi simple finish page (Probid 27 Dec "haan").
18. ✅ 0 set tick karke bhi workout save ho jaata tha: ab Finish sheet "No set is ticked yet…" + Keep going / Cancel workout; server bhi 0 set wala finish mana karta hai (Probid 27 Dec).
19. ✅ 0 weight / 0 reps wala set tick nahi hota (shake); Finish sheet me us exercise ke neeche chhota "No weight · not saved" (lamba text hataya, Probid 27 Dec).
20. ✅ Finish sheet ke buttons ek jaise (sab poori height; Cancel workout = safed, laal shabd, border), Probid 27 Dec.
21. ✅ 0 set tick = Finish sheet me sirf "No set is ticked yet. Tick at least one set to save this workout." + Keep going / Cancel workout; exercise list aur Complete unfinished sets nahi (grey values bhi gine nahi jaate), Probid 27 Dec.

### AM. Remaining se din chuno (Probid 26 Dec, voice note, D-132)
1. ✅ Remaining me "Start as ▾" dropdown: Start now, as today · Log for <us din> (kiya par log nahi kiya) · Done on another day (is hafte ka aaj se pehle ka khaali din, jaise Thursday; Wednesday ke liye ginta). Ek din ek workout.

### AN. Weekly check-in din aur date (Probid 29 Dec, Anish, D-133)
1. ✅ Forms "Filled 23 Dec" vs Logs "Sent Sun 27 Dec": Logs ab asli bheja hua din + time, alag din ho to "for Sun, 27 Dec"; Forms aur client History bhi wahi.
2. ✅ Send now wala weekly form khali dikhta tha: normal check-in ab usse link (purane bhi migration checkins 0015 se).
3. ✅ Forms me sabke liye "Every Sunday, 6:00 pm": ab client ka apna din + "filled Sunday or Monday".
4. ✅ Weekly sirf Sunday + Monday (Monday last day); uske baad agla "Opens Sun" lock, server bhi mana karta hai. Reminders dono din.
5. ✅ Admin option: Settings → Weekly check-in (Opens on, From, Open for 1–3 din), default Sunday 12 am, 2 din.
6. ✅ Week number plan ke hisaab se (card: "Har plan ka alag, line ke saath"); purana week apne plan ka number rakhta hai; Logs me "New plan from …" line.

### AO. Rest timer countdown (Probid 29 Dec, Android, D-134)
1. ✅ Set tick karne par rest countdown nahi chalta tha (workout timer Paused tha): ab rest hamesha chalta hai, aur paused workout me set tick karne par workout timer bhi chalu.
2. ✅ "Log for Monday" / Edit workout page par tick ke baad countdown nahi tha: ab live logger jaisi rest sheet + blue bar (Probid 29 Dec "sabhi me timer").

### AP. Food page se This week card (Probid 31 Dec, D-135)
1. ✅ Food page ka "This week" card hataya (phone + web). Checked 390, 600, 768, 900, 1024, 1280.

### AQ. Home yesterday check-in (Probid 31 Dec, D-136)
1. ✅ Home card → Yesterday's check-in → Fill now aaj ka page kholta tha aur aaj par save hota tha: ab kal ka page, kal par save.

### AR. Rest din par doosre din ka workout (Probid 1 Jan 2027, D-137)
1. ✅ Thursday (rest / missed) par aaj ka ya aage ka workout log: Train me us din → Log a workout ▾ (missed din: Log another ▾).
2. ✅ Remaining me aaj ka workout bhi, Start as ▾ → Log on Thursday (ya koi aur khali pichla din).
3. ✅ Day card ka shadow kam.
4. ✅ Phone: "This week" line + bars hataye; remaining count Remaining button par, "n of m done" title ke right me.

## Rollback ka asar
28 Oct ko `working` ko `develop` (`4ccacdd`) par wapas kiya gaya. D-61 … D-79 ka kaam (logger D-75, rest D-79, activity detail D-69, invite links D-70, meal-plan totals D-71, form config D-68, Progress weeks D-74, dark theme D-78, ...) sirf `/mnt/project-files/backup-oct28/working-before-rollback-d059df1.bundle` me hai. Jo items upar ⬜ hain par pehle bane the, unhe bundle se wapas laya ja sakta hai (Probid ki haan par).

## Park ki hui cheezein (jab tak Probid na bole mat banao)
Daily summary design · Gym news admin screen · phone health data · WhatsApp · Notification me picture (code me hai, switch OFF, AH 8). (iOS Live Activity 18 Dec ko park se nikla, AJ 1.)
