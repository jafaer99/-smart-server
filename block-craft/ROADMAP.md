# Roadmap

- [x] 0. Setup and first APK
- [x] 1. Board and dragging
- [x] 2. Core loop: tray, clearing, game over, restart
- [x] 3. Scoring, chain, praise words, sound and vibration
- [x] 4. Piece dealer: data-driven pieces, weights, seed, fairness
- [x] 5. Save and resume, best score, settings, Arabic/English
- [ ] 6. Paper-craft visuals, main menu, themes
- [ ] 7. Daily Challenge
- [ ] 8. Journey engine and world map
- [ ] 9. Level generator, solver bot, 1200 levels, endless levels
- [ ] 10. Remaining obstacles and tutorials
- [ ] 11. Buttons economy, daily gift, boosters, **hints**, themes shop, achievements
- [ ] 12. Banner, rewarded and interstitial ads (test IDs), consent
- [ ] 13. Remove Ads purchase
- [ ] 14. Polish, store material, signed release

## Added to the original brief

Requested by the owner: help and hints through rewarded ads.

- **Hint** (new): highlights a good spot for one tray piece. The spot comes
  from the solver bot (milestone 9).
- **Boosters** (Rotate, Swap, Scissors): bought with Buttons or earned with
  rewarded ads.
- **Saved balance**: hints and each booster have their own counter. A new
  player starts with 3 hints. The balance is kept between runs and app
  restarts.
- **Stocking up**: each rewarded ad adds 1 of the item the player picked. The
  player can watch several ads in a row and save the items for later, even
  while the balance is not empty. The item is never used automatically.
- Starting amounts and the reward per ad live in a config file.
- Built in milestone 11 with fake ads, connected to AdMob in milestone 12.
- Always optional: the player taps a button first. Not available in Daily
  Challenge, so it stays equal for everyone.
- The dealer never knows whether an ad was watched.

Requested by the owner: a small banner from version 1 (the brief had none).

- 320x50 dp at the bottom of the play screen, with a gap above it to avoid
  accidental taps. Hidden by Remove Ads.
- The layout and a fake banner exist since 0.3.1 (`Ads` autoload); milestone 12
  only swaps in the real AdMob banner.
