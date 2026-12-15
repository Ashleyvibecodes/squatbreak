# Squat Break

A small Mac menu bar app. When you've been sitting too long, it covers your whole screen until you've done your squats.

## Recommended setting

**15 squats every 30 minutes.** This is the default, and it takes about 50 seconds.

It comes from a small lab study with 14 healthy young adults, [Gillen 2021](https://doi.org/10.1152/japplphysiol.00796.2020) (not read in full, based on the abstract). Over a 7.5-hour day of sitting, they stood up from a chair and onto their toes 15 times, every 30 minutes. After lunch, their insulin rose less than on a day of uninterrupted sitting. Their blood sugar after breakfast didn't change.

The study measured single days, so it doesn't prove long-term health effects, and it didn't test which schedule works best.

I mainly use this to do my daily squats without noticing it, it keeps me fit and my legs strong ;)

## Choose your own

Click the 🏋️ in the menu bar:

- **Remind me after:** 10, 15, 20, 30, 45, 60 or 90 minutes
- **Number of squats:** 5, 10, 15, 20, 25, 30 or 40
- **Use recommended** takes you back to 15 squats every 30 minutes

## Install

1. Download `install-squat-break.sh` to your Downloads folder.
2. Run this in Terminal:

   ```
   bash ~/Downloads/install-squat-break.sh
   ```

If your Mac asks to install Apple's free Command Line Tools, click Install, wait until it finishes and run the line again. The app is built on your own Mac and starts when you log in.

## Good to know

- The app measures time at your Mac, not sitting itself. Five minutes without touching it counts as a break. Video and calls usually still count as sitting.
- You can postpone once by 5 minutes, or pause for an hour from the menu.
- It sets the pace, but it can't check that you really squat.
- It doesn't collect or send any data.

This is not medical advice. If squats hurt or you have an injury, check with a doctor or physiotherapist first.

## Remove

```
bash ~/Downloads/install-squat-break.sh uninstall
```

## License

MIT
