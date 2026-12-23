# D-130 · Daily check-in: each day its own answers, no false "required" error, whole numbers

**Date:** 2026-12-23 · **Asked by:** Probid ("aaj fill ki to kal wale me bhi same", "question fill nahi kiya wala
error har baar", "steps me decimal kyon"). Home was not touched (Probid: "home me kuch nahi karna").

## 1. Yesterday showed (and sent) today's answers
**Reason found:** every Check-ins page makes a new controller that first draws the saved copy of the page
(`me/checkins` cache) and then loads fresh. The saved copy is always the *open* day (today once today is sent).
When yesterday was picked on the strip (or opened from Home), the daily page filled its answers from that saved
copy, i.e. today's sent answers, and filled them only once. The fresh load then said "yesterday, not sent", so the
form showed today's answers and Send stored them on yesterday too. The offline "waiting" check-in
(`queuedDaily`) also had no day, so it could show as sent on another day.

**Now:** the saved copy is used only for the open day (no day picked). The daily page remembers which day (and
which sent check-in) its answers came from; another day always starts again from that day's own answers, the same
day refills when the fresh page arrives unless the client is typing. The offline check-in shows only on its own day
(`queuedDailyOn(day)`). Server was already per day (one daily per client per date), now covered by a test.

## 2. "Answer … first" for a question that looked filled
**Reason found:** on the daily page a Number question that is not the weight, with the "Stepper" input, showed the
client's last answer / the minimum / `0.0` as real text in the box, but that was not an answer. A required one
then blocked Send ("Answer … first") although a number was on screen, every time. The weekly check-in and coach
forms had been fixed for this in D-127, the daily page had not.

**Now:** every daily Number question except the weight uses the shared number answer: an empty box shows a grey
hint (the last answer) and a "Same as last time" chip; only a typed or picked number counts. Optional questions
can stay empty (server test: empty optional number, long answer and Yes / No, and a follow-up of a No).

## 3. Whole number or decimal per Number question
**Reason found:** the server saved every number as a decimal (`float`), so steps came back as `8500.0` and the
client, the coach review and the forms list printed "8500.0".

**Now:** the builder's Number panel has **Numbers: Whole number · Decimal allowed** (replaces the old "Decimals"
switch; default Decimal allowed). Steps (the Steps tag) is always whole and shows no choice. Whole questions take
digits only in the box, the server refuses 4.5 there and stores whole numbers as whole numbers; numbers print
without ".0". Migration `checkins 0014` turns old whole answers (8500.0) into 8500 (data only, runs at api start).

Also: a modal opened on a computer and then made narrow (phone width) no longer throws a debug assertion in its
footer (`showAppModal`).
