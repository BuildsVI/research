---
title: "Bitcoin's Weekend Effect: 50 Weeks of Return Data"
date: 2026-09-18
section: crypto
summary: "Fifty weekends of Bitcoin, Friday to Sunday. Flat on average, skewed to the downside, weakly mean-reverting into Monday."
tags: [Bitcoin, Market microstructure, Seasonality, Python]
---

## Question

Does Bitcoin behave differently over the weekend, when institutional flow, ETFs and macro data are switched off? And does the weekend tell you anything about Monday?

## Data and method

- **Primary series:** Coinbase Exchange BTC-USD, daily and hourly candles from the public API.
- **Independent check:** Kraken XBT/USD daily candles. Across the 50 Fridays and Sundays the two exchanges differ by at most **0.066 percentage points** (mean 0.021pp).
- **Days close at 00:00 UTC.** Window: Friday 3 October 2025 to Monday 14 September 2026, 50 complete consecutive weekends.
- **A note on "Monday open":** spot BTC trades 24/7, so Monday's open is Sunday's last tick (the difference was ±0.01% at most, median 0.00%). Instead I measure the **Monday session** (open to close) and a **CME-style gap** (Friday 16:00 CT to Sunday 17:00 CT, replicated with spot at those exact timestamps).

## Results: Friday close to Sunday close

<figure><svg viewBox="0 0 800 260" role="img" aria-label="Friday-close to Sunday-close BTC change, 50 weekends" style="width:100%;height:auto"><line x1="0" x2="800" y1="20.0" y2="20.0" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="17.0" font-size="11" fill="currentColor" fill-opacity="0.6">+4%</text><line x1="0" x2="800" y1="53.8" y2="53.8" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="50.8" font-size="11" fill="currentColor" fill-opacity="0.6">+2%</text><line x1="0" x2="800" y1="87.7" y2="87.7" stroke="currentColor" stroke-opacity="0.35"/><text x="2" y="84.7" font-size="11" fill="currentColor" fill-opacity="0.6">+0%</text><line x1="0" x2="800" y1="121.5" y2="121.5" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="118.5" font-size="11" fill="currentColor" fill-opacity="0.6">-2%</text><line x1="0" x2="800" y1="155.4" y2="155.4" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="152.4" font-size="11" fill="currentColor" fill-opacity="0.6">-4%</text><line x1="0" x2="800" y1="189.2" y2="189.2" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="186.2" font-size="11" fill="currentColor" fill-opacity="0.6">-6%</text><line x1="0" x2="800" y1="223.1" y2="223.1" stroke="currentColor" stroke-opacity="0.1"/><text x="2" y="220.1" font-size="11" fill="currentColor" fill-opacity="0.6">-8%</text><rect x="2.4" y="71.1" width="11.2" height="16.6" fill="#1d2bd8"><title>03/10/25: +0.98%</title></rect><rect x="18.4" y="56.4" width="11.2" height="31.3" fill="#1d2bd8"><title>10/10: +1.85%</title></rect><rect x="34.4" y="52.5" width="11.2" height="35.2" fill="#1d2bd8"><title>17/10: +2.08%</title></rect><rect x="50.4" y="34.2" width="11.2" height="53.5" fill="#1d2bd8"><title>24/10: +3.16%</title></rect><rect x="66.4" y="72.5" width="11.2" height="15.2" fill="#1d2bd8"><title>31/10: +0.90%</title></rect><rect x="82.4" y="64.5" width="11.2" height="23.2" fill="#1d2bd8"><title>07/11: +1.37%</title></rect><rect x="98.4" y="87.7" width="11.2" height="5.8" fill="#c2410c"><title>14/11: -0.34%</title></rect><rect x="114.4" y="53.2" width="11.2" height="34.5" fill="#1d2bd8"><title>21/11: +2.04%</title></rect><rect x="130.4" y="87.7" width="11.2" height="10.0" fill="#c2410c"><title>28/11: -0.59%</title></rect><rect x="146.4" y="67.7" width="11.2" height="20.0" fill="#1d2bd8"><title>05/12: +1.18%</title></rect><rect x="162.4" y="87.7" width="11.2" height="39.4" fill="#c2410c"><title>12/12: -2.33%</title></rect><rect x="178.4" y="77.2" width="11.2" height="10.5" fill="#1d2bd8"><title>19/12: +0.62%</title></rect><rect x="194.4" y="76.4" width="11.2" height="11.3" fill="#1d2bd8"><title>26/12: +0.67%</title></rect><rect x="210.4" y="58.8" width="11.2" height="28.9" fill="#1d2bd8"><title>02/01/26: +1.71%</title></rect><rect x="226.4" y="81.1" width="11.2" height="6.6" fill="#1d2bd8"><title>09/01: +0.39%</title></rect><rect x="242.4" y="87.7" width="11.2" height="33.2" fill="#c2410c"><title>16/01: -1.96%</title></rect><rect x="258.4" y="87.7" width="11.2" height="55.2" fill="#c2410c"><title>23/01: -3.26%</title></rect><rect x="274.4" y="87.7" width="11.2" height="145.2" fill="#c2410c"><title>30/01: -8.58%</title></rect><rect x="290.4" y="87.7" width="11.2" height="5.9" fill="#c2410c"><title>06/02: -0.35%</title></rect><rect x="306.4" y="87.7" width="11.2" height="0.5" fill="#c2410c"><title>13/02: -0.03%</title></rect><rect x="322.4" y="87.7" width="11.2" height="9.1" fill="#c2410c"><title>20/02: -0.54%</title></rect><rect x="338.4" y="87.7" width="11.2" height="2.4" fill="#c2410c"><title>27/02: -0.14%</title></rect><rect x="354.4" y="87.7" width="11.2" height="53.1" fill="#c2410c"><title>06/03: -3.14%</title></rect><rect x="370.4" y="42.7" width="11.2" height="45.0" fill="#1d2bd8"><title>13/03: +2.66%</title></rect><rect x="386.4" y="87.7" width="11.2" height="63.6" fill="#c2410c"><title>20/03: -3.76%</title></rect><rect x="402.4" y="87.7" width="11.2" height="10.2" fill="#c2410c"><title>27/03: -0.60%</title></rect><rect x="418.4" y="36.1" width="11.2" height="51.6" fill="#1d2bd8"><title>03/04: +3.05%</title></rect><rect x="434.4" y="87.7" width="11.2" height="52.0" fill="#c2410c"><title>10/04: -3.07%</title></rect><rect x="450.4" y="87.7" width="11.2" height="71.9" fill="#c2410c"><title>17/04: -4.25%</title></rect><rect x="466.4" y="61.3" width="11.2" height="26.4" fill="#1d2bd8"><title>24/04: +1.56%</title></rect><rect x="482.4" y="80.6" width="11.2" height="7.1" fill="#1d2bd8"><title>01/05: +0.42%</title></rect><rect x="498.4" y="45.2" width="11.2" height="42.5" fill="#1d2bd8"><title>08/05: +2.51%</title></rect><rect x="514.4" y="87.7" width="11.2" height="35.4" fill="#c2410c"><title>15/05: -2.09%</title></rect><rect x="530.4" y="53.3" width="11.2" height="34.4" fill="#1d2bd8"><title>22/05: +2.03%</title></rect><rect x="546.4" y="83.0" width="11.2" height="4.7" fill="#1d2bd8"><title>29/05: +0.28%</title></rect><rect x="562.4" y="24.7" width="11.2" height="63.0" fill="#1d2bd8"><title>05/06: +3.72%</title></rect><rect x="578.4" y="30.0" width="11.2" height="57.7" fill="#1d2bd8"><title>12/06: +3.41%</title></rect><rect x="594.4" y="87.7" width="11.2" height="6.4" fill="#c2410c"><title>19/06: -0.38%</title></rect><rect x="610.4" y="87.7" width="11.2" height="14.9" fill="#c2410c"><title>26/06: -0.88%</title></rect><rect x="626.4" y="58.9" width="11.2" height="28.8" fill="#1d2bd8"><title>03/07: +1.70%</title></rect><rect x="642.4" y="87.7" width="11.2" height="10.3" fill="#c2410c"><title>10/07: -0.61%</title></rect><rect x="658.4" y="66.9" width="11.2" height="20.8" fill="#1d2bd8"><title>17/07: +1.23%</title></rect><rect x="674.4" y="54.5" width="11.2" height="33.2" fill="#1d2bd8"><title>24/07: +1.96%</title></rect><rect x="690.4" y="69.6" width="11.2" height="18.1" fill="#1d2bd8"><title>31/07: +1.07%</title></rect><rect x="706.4" y="87.7" width="11.2" height="1.2" fill="#c2410c"><title>07/08: -0.07%</title></rect><rect x="722.4" y="87.7" width="11.2" height="3.7" fill="#c2410c"><title>14/08: -0.22%</title></rect><rect x="738.4" y="87.7" width="11.2" height="12.9" fill="#c2410c"><title>21/08: -0.76%</title></rect><rect x="754.4" y="87.7" width="11.2" height="3.7" fill="#c2410c"><title>28/08: -0.22%</title></rect><rect x="770.4" y="73.6" width="11.2" height="14.0" fill="#1d2bd8"><title>04/09: +0.83%</title></rect><rect x="786.4" y="87.7" width="11.2" height="9.0" fill="#c2410c"><title>11/09: -0.53%</title></rect><text x="8.0" y="256" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">03/10/25</text><text x="216.0" y="256" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">02/01/26</text><text x="408.0" y="256" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">27/03</text><text x="600.0" y="256" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">19/06</text><text x="792.0" y="256" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">11/09</text></svg><figcaption>Blue: weekend up. Orange: weekend down. Hover a bar for the date and value.</figcaption></figure>

| Metric | Value |
|---|---|
| Mean | **+0.09%** |
| Median | **+0.34%** |
| Standard deviation | 2.25% |
| Positive weekends | 26 / 50 (52%) |
| Best | +3.72% (5 Jun 2026) |
| Worst | **-8.58%** (30 Jan 2026) |
| t-statistic of the mean | +0.30 |
| Average weekend high/low range | 3.56% |

By day: Saturday mean -0.08% (median +0.09%), Sunday mean +0.17% (median +0.01%). The following Monday: mean +0.36%, median +0.35%, positive 29 times out of 50. The CME-style gap: mean -0.03%, median +0.33%, up in 31 of 50, range +4.48% to -8.22%.

## What the numbers say

**1. The weekend is directionally flat.** A mean of +0.09% with a t-stat of 0.30 is indistinguishable from zero. There is no exploitable weekend drift in this sample.

**2. But it is skewed to the downside.** The median is positive while the mean is near zero because the left tail is much longer: worst -8.58% against best +3.72%. Six weekends fell more than 3%; four rose more than 3%. The typical weekend drifts slightly up, with an occasional sharp gap down (30 Jan 2026: -6.49% on the Saturday alone).

**3. Lower volatility, not calm.** Average daily volatility on Saturday and Sunday was 1.51% versus 2.61% Monday to Friday. Weekend volume on Coinbase was **41%** of an average weekday. The intra-weekend range still averaged 3.56% and reached 11.27%.

**4. The bear market was built on weekdays.** Over the window BTC went from 122,318 to 78,175 (**-36.1%**). Holding only from Friday close to Sunday close across the 50 weekends would have returned **+3.50%**. The damage happened when institutional flow, ETFs and macro data were live.

**5. The weekend does not predict Monday; if anything, the opposite.** The correlation between the weekend move and the Monday session was **-0.266**, and they had the same sign only 23 times out of 50. Weekends down more than 3% were followed by an up Monday in 5 of 6 cases (+2.30%, +3.73%, +4.47%, +5.22%, +2.77%). Small sample, but it points to mean reversion of the weekend gap rather than continuation.

**6. No obvious regime change.** First 25 weekends: mean -0.22%, 13 positive. Last 25: mean +0.40%, 13 positive. Within noise.

## Caveats

Fifty observations is a small sample for tail behaviour, and the window is dominated by a single drawdown. The Monday reversal after large down weekends is a hypothesis worth testing over a longer history and with transaction costs, not a strategy.

## Full data

| # | Friday | Fri close | Sun close | Fri→Sun | Monday session |
|---|---|---|---|---|---|
| 1 | 03/10/25 | 122,318 | 123,521 | +0.98% | +0.97% |
| 2 | 10/10/25 | 112,980 | 115,068 | +1.85% | +0.18% |
| 3 | 17/10/25 | 106,463 | 108,677 | +2.08% | +1.74% |
| 4 | 24/10/25 | 111,042 | 114,548 | +3.16% | -0.41% |
| 5 | 31/10/25 | 109,555 | 110,536 | +0.90% | -3.60% |
| 6 | 07/11/25 | 103,284 | 104,695 | +1.37% | +1.23% |
| 7 | 14/11/25 | 94,504 | 94,184 | -0.34% | -2.21% |
| 8 | 21/11/25 | 85,069 | 86,808 | +2.04% | +1.68% |
| 9 | 28/11/25 | 90,903 | 90,370 | -0.59% | -4.52% |
| 10 | 05/12/25 | 89,345 | 90,402 | +1.18% | +0.28% |
| 11 | 12/12/25 | 90,278 | 88,172 | -2.33% | -1.99% |
| 12 | 19/12/25 | 88,093 | 88,640 | +0.62% | -0.09% |
| 13 | 26/12/25 | 87,296 | 87,877 | +0.67% | -0.87% |
| 14 | 02/01/26 | 89,958 | 91,494 | +1.71% | +2.60% |
| 15 | 09/01/26 | 90,515 | 90,872 | +0.39% | +0.34% |
| 16 | 16/01/26 | 95,504 | 93,634 | -1.96% | -1.14% |
| 17 | 23/01/26 | 89,475 | 86,562 | -3.26% | +1.95% |
| 18 | 30/01/26 | 84,111 | 76,896 | -8.58% | +2.30% |
| 19 | 06/02/26 | 70,528 | 70,279 | -0.35% | -0.25% |
| 20 | 13/02/26 | 68,812 | 68,792 | -0.03% | +0.10% |
| 21 | 20/02/26 | 67,984 | 67,618 | -0.54% | -4.42% |
| 22 | 27/02/26 | 65,860 | 65,769 | -0.14% | +4.65% |
| 23 | 06/03/26 | 68,108 | 65,971 | -3.14% | +3.73% |
| 24 | 13/03/26 | 70,944 | 72,830 | +2.66% | +2.82% |
| 25 | 20/03/26 | 70,497 | 67,845 | -3.76% | +4.47% |
| 26 | 27/03/26 | 66,353 | 65,957 | -0.60% | +1.18% |
| 27 | 03/04/26 | 66,960 | 69,005 | +3.05% | -0.22% |
| 28 | 10/04/26 | 72,998 | 70,755 | -3.07% | +5.22% |
| 29 | 17/04/26 | 77,098 | 73,823 | -4.25% | +2.77% |
| 30 | 24/04/26 | 77,462 | 78,674 | +1.56% | -1.66% |
| 31 | 01/05/26 | 78,234 | 78,559 | +0.42% | +1.65% |
| 32 | 08/05/26 | 80,189 | 82,200 | +2.51% | -0.58% |
| 33 | 15/05/26 | 79,059 | 77,408 | -2.09% | -0.60% |
| 34 | 22/05/26 | 75,444 | 76,976 | +2.03% | +0.35% |
| 35 | 29/05/26 | 73,367 | 73,575 | +0.28% | -3.07% |
| 36 | 05/06/26 | 61,032 | 63,303 | +3.72% | -0.38% |
| 37 | 12/06/26 | 63,538 | 65,707 | +3.41% | +0.87% |
| 38 | 19/06/26 | 63,475 | 63,236 | -0.38% | +1.13% |
| 39 | 26/06/26 | 60,003 | 59,474 | -0.88% | +1.16% |
| 40 | 03/07/26 | 62,520 | 63,580 | +1.70% | +0.66% |
| 41 | 10/07/26 | 64,128 | 63,740 | -0.61% | -2.31% |
| 42 | 17/07/26 | 63,894 | 64,682 | +1.23% | +0.82% |
| 43 | 24/07/26 | 64,083 | 65,341 | +1.96% | -2.52% |
| 44 | 31/07/26 | 62,826 | 63,499 | +1.07% | -0.05% |
| 45 | 07/08/26 | 64,892 | 64,849 | -0.07% | -1.44% |
| 46 | 14/08/26 | 62,975 | 62,837 | -0.22% | +2.62% |
| 47 | 21/08/26 | 78,326 | 77,729 | -0.76% | +1.61% |
| 48 | 28/08/26 | 77,839 | 77,665 | -0.22% | +1.15% |
| 49 | 04/09/26 | 79,675 | 80,339 | +0.83% | -1.55% |
| 50 | 11/09/26 | 77,209 | 76,800 | -0.53% | +1.79% |

*Personal research. Not investment advice.*
