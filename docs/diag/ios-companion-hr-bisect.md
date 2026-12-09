# iOS companion heart rate bisect

The comparison uses an iPhone 14 Pro and Apple Watch Series 12. The owner previously confirmed that the watch-only build at `608c03d` recorded heart rate. The original report described missing live heart rate on the watch during a phone-started ride at `bf62f8c`.

## `bf62f8c` — phone-started ride

- Install: Built the `CaPowHr` Debug scheme from a detached worktree for `bf62f8c`. Installed the iPhone app on the iPhone and its embedded watch app on the Series 12 in place.
- Protocol: The owner started an Indoor Cycle on the iPhone and saved the ride.
- Result: The owner confirmed mirroring. The iPhone companion screenshot shows live heart rate and cycling metrics. Apple Fitness shows a saved Indoor Cycle with heart-rate samples and both heart-rate and power-zone summaries.
- Health entries, HR source, and live HR on the watch within 15 seconds: Unconfirmed.
- Zone display: The owner flagged the heart-rate bar colors and asked to defer investigation of the Zone 2 thresholds to Claude. The iPhone shows a green HR Zone 2 bar where Apple Fitness uses cyan. The zone numbers in the screenshot agree with the displayed Apple Fitness ranges. The phone renders the zone index and count received from the watch and derives its own color from a palette shared by the HR and power bars.

## Watch-started ride and bisect — deferred

The owner chose to proceed without a watch-started result. The planned test starts with checking Heart Rate read access for each CaPowHr entry in iPhone Health. It then calls for a two-minute Indoor Cycle started on the watch with HR Source set to Apple Watch, checking for live heart rate within 15 seconds and for saved heart rate in Apple Fitness.

The phone-started result confirms successful mirroring and saving heart rate on that ride. Whether live heart rate was visible on the watch and whether the original symptom is reproducible remain open. The earlier commits were not tested. `bf62f8c` remains installed on both devices.
