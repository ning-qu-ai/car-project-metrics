---
name: mtbf-planner
description: >
  Calculates reliability demonstration test plans for vehicle dogfood programs using the
  Chi-Squared confidence bound method. Given test parameters, computes whether the test
  window is sufficient to prove a target MTBF, and suggests adjustments if not.
  Also serves as the full explanation of how the MTBF Validation Planner tool was built —
  its statistical foundations, derivation, design decisions, and implementation details.
  Trigger on phrases like "plan the MTBF test", "can we demonstrate MTBF in X weeks",
  "what MTBF can we prove", "reliability validation plan", "how many test hours do I need",
  "adjust the reliability metric", "how did we come up with this", "explain the MTBF formula",
  or "how does the calculator work".
---

# MTBF Validation Planner Skill

## Description
Calculates reliability demonstration test plans for vehicle dogfood programs using the Chi-Squared confidence bound method. Given test parameters, computes whether the test window is sufficient to prove a target MTBF, and suggests adjustments if not.

Also serves as the full explanation of how the [MTBF Validation Planner tool](mtbf-planner.html) was built — its statistical foundations, derivation, design decisions, and implementation details.

**Trigger phrases:** "plan the MTBF test", "can we demonstrate MTBF in X weeks", "what MTBF can we prove", "reliability validation plan", "how many test hours do I need", "adjust the reliability metric", "how did we come up with this", "explain the MTBF formula", "how does the calculator work"

---

## Origin & Context

This tool was created to answer a real question raised by Ning Qu in the `#project-applied-car-q1-2026-03-31` Slack thread (thread_ts: `1773189156.742569`):

> *"Not sure if we have 2–3 weeks of dedicated time. In terms of our reliability metric, how much time do we need for the high-level reliability metric and when do we plan to get started — and if we don't have enough time, do we need to adjust those metrics given the projected time constraints?"*

The two reliability targets under discussion:
- **Stranding Metric:** MTBF (Mean Time Between Failures) ≥ 105 hours
  - Assumption: 15 drives/day × 1h each, 1 failure/week → 105 hrs/failure
- **Bootup Success Metric:** MCBF (Mean Cycles Between Failures) ≥ 95.2%
  - Assumption: 5 failures out of 105 bootup trials

The question was: can these be statistically demonstrated with only 1 test car and 2 weeks remaining in Q1?

---

## Why Chi-Squared? (Statistical Foundation)

### The Core Assumption: Exponential Failure Distribution
Vehicle stranding events (software crashes, system faults stopping a drive) are modeled as a **Poisson process** — failures occur randomly and independently at a constant rate λ. Under this model:
- Time between failures follows an **Exponential distribution**
- MTBF = 1/λ (the parameter we want to estimate)

This is the standard model for electronic/software system reliability and is the basis for MIL-HDBK-189C and IEC 61709 reliability standards.

### Deriving the Confidence Bound
For a **time-terminated test** (you run for a fixed duration T, regardless of how many failures occur):

The total test time T, given true MTBF = θ, follows:
```
2T/θ  ~  χ²(2r + 2)    [chi-squared with 2r+2 degrees of freedom]
```
Where r = number of failures observed. The "+2" in the degrees of freedom accounts for the uncertainty when r=0 (you haven't observed a failure yet, so you must still bound the MTBF).

From this distribution, we can make a one-sided confidence statement:
```
P( θ ≥ 2T / χ²(confidence, 2r+2) ) = confidence
```

Therefore, the **lower (1-sided) confidence bound on MTBF** is:
```
MTBF_lower = 2T / χ²(confidence_level, 2r+2)
```

This is the demonstrated MTBF — the value you can claim with the stated confidence that the true MTBF is at least this high.

### Why "Upper Quantile" of Chi-Squared
A common confusion: we use `χ²(confidence, df)` — the **confidence-th percentile** (e.g., the 90th percentile for 90% confidence). This is the *upper* region of chi-squared.

Intuitively: a larger chi-squared value makes the lower MTBF bound smaller (more conservative). By using the 90th percentile, we're saying "even in the unlucky 90% of cases, our MTBF is at least X." This is the correct direction for a lower bound.

**Important correction:** An early version of this tool incorrectly used `χ²(alpha, df)` where `alpha = 1 - confidence`. This produced wildly optimistic (wrong) MTBF values. The fix was to use `χ²(confidence/100, df)` directly.

### Special Case: r = 0 (Zero-Failure Test)
When no failures are observed, `df = 2(0)+2 = 2`, and the chi-squared CDF simplifies beautifully:
```
χ²(p, 2) = -2 × ln(1-p)
```
At 90% confidence: χ²(0.9, 2) = -2 × ln(0.1) = 4.605

This means: T_required = MTBF_target × 4.605 / 2 = **2.30 × MTBF_target**

To demonstrate MTBF = 105h at 90% confidence with zero failures, you need **2.30 × 105 = 242 hours** of testing.

---

## Core Formulas

### Formula 1: Demonstrated MTBF from actual test data
```
MTBF_demonstrated = 2T / χ²(C, 2r+2)
```

### Formula 2: Required test hours to prove a target MTBF
```
T_required = MTBF_target × χ²(C, 2r+2) / 2
```

### Formula 3: Available test hours from logistics
```
T_available = test_days × drives_per_day × hours_per_drive
```

### Formula 4: Feasibility check
```
feasible = T_available ≥ T_required
shortfall_hours = T_required - T_available
shortfall_days  = shortfall_hours / (drives_per_day × hours_per_drive)
```

**Variable definitions:**
| Symbol | Meaning | Example |
|--------|---------|---------|
| T | Total accumulated test hours | 210 |
| r | Number of failures observed during test | 0 |
| C | Required confidence level (as decimal) | 0.90 |
| χ²(C, df) | Chi-squared quantile at probability C, df degrees of freedom | 4.605 |
| MTBF_target | Target MTBF to demonstrate (hours) | 105 |

---

## Chi-Squared Reference Table

### r = 0 failures (zero-failure test), df = 2
| Confidence | χ²(C, 2) | Multiplier (T = M × MTBF) | Notes |
|------------|----------|--------------------------|-------|
| 60% | 1.833 | 0.92× | Very low confidence — not recommended |
| 70% | 2.408 | 1.20× | Minimal statistical rigor |
| 80% | 3.219 | 1.61× | Acceptable for internal milestones |
| 90% | 4.605 | 2.30× | **Recommended standard** |
| 95% | 5.991 | 3.00× | Higher rigor, often used for safety claims |
| 99% | 9.210 | 4.61× | Extremely conservative |

### Effect of allowing failures (df = 2r+2)
Allowing more failures requires *more* total test hours, not less:
| Failures (r) | df | χ²(0.9, df) | T needed for MTBF=105h @ 90% |
|-------------|-----|-------------|-------------------------------|
| 0 | 2 | 4.605 | 242h |
| 1 | 4 | 7.779 | 408h |
| 2 | 6 | 10.645 | 559h |
| 5 | 12 | 18.549 | 975h |
| 10 | 22 | 30.813 | 1,618h |

**Key insight:** Allowing failures is *not* a shortcut — it makes the test harder. Zero-failure tests are the most efficient way to demonstrate MTBF when test time is limited.

---

## Applied Car Q1 Analysis Results

Running the formula against the actual Applied Car situation (as of March 2026):

**Parameters:**
- Target MTBF: 105 hours
- Test vehicle: Greyson (1 car)
- Available: 14 days (before Q1 close March 31)
- Max intensity: 15 drives/day × 1h = 15 hrs/day
- Total available hours: 14 × 15 = **210 hours**

**Results at 0 failures:**
| Confidence | Achievable MTBF (210h) | Meets 105h target? | Required days for 105h |
|------------|------------------------|-------------------|------------------------|
| 70% | 174h | ✅ Yes | 8.4 days |
| 80% | 131h | ✅ Yes | 11.2 days |
| 90% | 92h | ❌ No (87%) | 16.0 days |
| 95% | 71h | ❌ No (67%) | 20.8 days |

**Scenario analysis by test intensity (14 days, 0 failures):**
| Drives/day | Total hrs | MTBF@80% | MTBF@90% | MTBF@95% |
|------------|-----------|-----------|-----------|-----------|
| 2 | 28h | 17h | 12h | 9h |
| 3 | 42h | 26h | 18h | 14h |
| 5 | 70h | 44h | 31h | 23h |
| 8 | 112h | 70h | 49h | 37h |
| 10 | 140h | 87h | 61h | 47h |
| 15 | 210h | **131h ✅** | **92h** | 71h |

**Recommendations from this analysis:**
1. **Keep 105h target, accept 80% confidence** → 11.2 days at 15 hrs/day ✅ feasible
2. **Adjust target to 92h at 90% confidence** → exactly 14 days at 15 hrs/day ✅ feasible
3. **Keep 105h at 90%** → extend schedule 2 days to 16 days ✅ just barely feasible
4. **Nirav's 2-drives/day proposal** → only claims ~12h MTBF at 90% conf ❌ meaningless

---

## Numerical Methods

### Chi-Squared Quantile: Wilson-Hilferty Approximation
The chi-squared quantile χ²(p, k) is computed using the Wilson-Hilferty cube-root transformation, which approximates the chi-squared distribution as a shifted/scaled normal:

```
χ²(p, k) ≈ k × (1 - 2/(9k) + z_p × √(2/(9k)))³

Where z_p = Φ⁻¹(p) = the standard normal quantile (probit function)
```

This approximation is accurate to within 0.5% for k ≥ 2 (our minimum df is 2, so this always holds).

### Standard Normal Quantile: Acklam's Rational Approximation
The probit function Φ⁻¹(p) is computed using Acklam's piecewise rational approximation, accurate to ~10⁻⁹:

```python
def normal_quantile(p):
    """Acklam's rational approximation — accurate to ~1e-9"""
    a = [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02,
          1.383577518672690e+02, -3.066479806614716e+01,  2.506628277459239e+00]
    b = [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02,
          6.680131188771972e+01, -1.328068155288572e+01]
    c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00,
         -2.549732539343734e+00,  4.374664141464968e+00,  2.938163982698783e+00]
    d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
    pLow, pHigh = 0.02425, 1 - 0.02425
    if p < pLow:
        q = math.sqrt(-2 * math.log(p))
        return (((((c[0]*q+c[1])*q+c[2])*q+c[3])*q+c[4])*q+c[5]) / ((((d[0]*q+d[1])*q+d[2])*q+d[3])*q+1)
    elif p <= pHigh:
        q = p - 0.5; r = q*q
        return (((((a[0]*r+a[1])*r+a[2])*r+a[3])*r+a[4])*r+a[5])*q / (((((b[0]*r+b[1])*r+b[2])*r+b[3])*r+b[4])*r+1)
    else:
        q = math.sqrt(-2 * math.log(1-p))
        return -(((((c[0]*q+c[1])*q+c[2])*q+c[3])*q+c[4])*q+c[5]) / ((((d[0]*q+d[1])*q+d[2])*q+d[3])*q+1)

def chi2_quantile(p, k):
    """Wilson-Hilferty approximation — accurate for k >= 2"""
    z = normal_quantile(p)
    h = 2 / (9 * k)
    return k * max(0, 1 - h + z * math.sqrt(h)) ** 3
```

These two functions are implemented identically in both the Python skill and the JavaScript calculator to ensure consistent results.

---

## Full Python Implementation

```python
import math

# ── Statistical functions ──────────────────────────────────────────────────────

def normal_quantile(p):
    """Acklam's rational approximation for the standard normal quantile (probit)."""
    a = [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02,
          1.383577518672690e+02, -3.066479806614716e+01,  2.506628277459239e+00]
    b = [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02,
          6.680131188771972e+01, -1.328068155288572e+01]
    c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00,
         -2.549732539343734e+00,  4.374664141464968e+00,  2.938163982698783e+00]
    d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
    pLow, pHigh = 0.02425, 1 - 0.02425
    if p < pLow:
        q = math.sqrt(-2 * math.log(p))
        return (((((c[0]*q+c[1])*q+c[2])*q+c[3])*q+c[4])*q+c[5]) / ((((d[0]*q+d[1])*q+d[2])*q+d[3])*q+1)
    elif p <= pHigh:
        q = p - 0.5; r = q*q
        return (((((a[0]*r+a[1])*r+a[2])*r+a[3])*r+a[4])*r+a[5])*q / (((((b[0]*r+b[1])*r+b[2])*r+b[3])*r+b[4])*r+1)
    else:
        q = math.sqrt(-2 * math.log(1-p))
        return -(((((c[0]*q+c[1])*q+c[2])*q+c[3])*q+c[4])*q+c[5]) / ((((d[0]*q+d[1])*q+d[2])*q+d[3])*q+1)

def chi2_quantile(p, k):
    """Wilson-Hilferty approximation for chi-squared quantile. Accurate for k >= 2."""
    z = normal_quantile(p)
    h = 2 / (9 * k)
    return k * max(0, 1 - h + z * math.sqrt(h)) ** 3

# ── MTBF core functions ────────────────────────────────────────────────────────

def achievable_mtbf(total_hours, failures, confidence_pct):
    """
    Lower confidence bound on MTBF given test data.
    MTBF_lower = 2T / χ²(confidence, 2r+2)
    NOTE: use confidence_pct/100 (NOT alpha = 1-confidence) as the chi2 argument.
    """
    chi2 = chi2_quantile(confidence_pct / 100, 2 * failures + 2)
    return 2 * total_hours / chi2

def required_hours(target_mtbf, failures, confidence_pct):
    """
    Hours needed to demonstrate target_mtbf at given confidence with given max failures.
    T_required = MTBF_target × χ²(confidence, 2r+2) / 2
    """
    chi2 = chi2_quantile(confidence_pct / 100, 2 * failures + 2)
    return target_mtbf * chi2 / 2

# ── Analysis ───────────────────────────────────────────────────────────────────

def analyze(target_mtbf=105, test_days=14, drives_per_day=15,
            hours_per_drive=1.0, confidence=90, max_failures=0):

    total   = test_days * drives_per_day * hours_per_drive
    req     = required_hours(target_mtbf, max_failures, confidence)
    achiev  = achievable_mtbf(total, max_failures, confidence)
    short   = req - total
    req_days = req / (drives_per_day * hours_per_drive)

    print(f"{'='*50}")
    print(f"MTBF VALIDATION PLAN")
    print(f"{'='*50}")
    print(f"Target MTBF:      {target_mtbf}h @ {confidence}% confidence")
    print(f"Test Window:      {test_days} days")
    print(f"Daily Intensity:  {drives_per_day} drives × {hours_per_drive}h = {drives_per_day*hours_per_drive}h/day")
    print(f"Max Failures:     {max_failures}")
    print(f"Total Hours:      {total:.0f}h")
    print()
    print(f"Required Hours:   {req:.0f}h  [{target_mtbf} × {chi2_quantile(confidence/100, 2*max_failures+2):.3f} / 2]")
    print(f"Available Hours:  {total:.0f}h")
    print(f"Shortfall:        {short:+.0f}h  (~{short/(drives_per_day*hours_per_drive):+.1f} days)")
    print()
    print(f"Achievable MTBF:")
    for c in [70, 80, 90, 95]:
        m = achievable_mtbf(total, max_failures, c)
        ok = "✓" if m >= target_mtbf else "✗"
        print(f"  @ {c}% confidence: {m:.1f}h  {ok}")
    print()
    feasible = total >= req
    print(f"VERDICT: {'✅ FEASIBLE' if feasible else '❌ NOT FEASIBLE'}")
    if not feasible:
        print(f"\nRECOMMENDATIONS:")
        print(f"  1. Adjust target to {achiev:.0f}h MTBF (achievable at {confidence}% conf in {test_days} days)")
        print(f"  2. Accept 80% confidence → needs {required_hours(target_mtbf,max_failures,80)/(drives_per_day*hours_per_drive):.1f} days")
        print(f"  3. Add {math.ceil(short/(drives_per_day*hours_per_drive))} days to schedule")
        min_drives = math.ceil(req / (test_days * hours_per_drive))
        print(f"  4. Push to {min_drives} drives/day to hit target in {test_days} days")
    print(f"{'='*50}")

# Run with Applied Car defaults
analyze()
```

---

## Inputs

| Parameter | Description | Default |
|-----------|-------------|---------|
| `target_mtbf` | MTBF to demonstrate (hours) | 105 |
| `test_days` | Available calendar days | 14 |
| `drives_per_day` | Test drives per day | 15 |
| `hours_per_drive` | Drive duration (hours) | 1.0 |
| `confidence` | Required confidence level (%) | 90 |
| `max_failures` | Max tolerated test failures | 0 |

---

## Output Format

```
📊 MTBF VALIDATION PLAN
═══════════════════════════════════════
Target MTBF:         105h @ 90% confidence
Test Window:         14 days
Daily Intensity:     15 drives × 1h = 15h/day
Total Test Hours:    210h

Required Hours:      242h   [105 × 4.605 / 2]
Available Hours:     210h
Shortfall:           -32h  (~2.2 days)

Achievable MTBF (with 210h, 0 failures):
  @ 70% confidence: 174h  ✓
  @ 80% confidence: 131h  ✓ exceeds target
  @ 90% confidence:  92h  ✗ misses target
  @ 95% confidence:  71h  ✗

VERDICT: ❌ Cannot demonstrate 105h MTBF at 90% confidence in 14 days.

RECOMMENDATIONS:
1. Adjust target to 92h MTBF (achievable at 90% conf, 14 days, 0 failures)
2. Keep 105h target, accept 80% confidence → only needs 11.2 days ✓
3. Add 2 days to schedule → 16 days makes 90% confidence achievable
4. Push to 17 drives/day → meets target in exactly 14 days
═══════════════════════════════════════
```

---

## Design Decisions & Tradeoffs

| Decision | Rationale |
|----------|-----------|
| Time-terminated (not failure-terminated) test | You don't know when failures will occur; you plan around calendar time |
| Zero-failure as default | Most test-efficient; each failure *adds* required hours, not reduces |
| One-sided lower bound only | We care about "at least this good", not a two-sided interval |
| Wilson-Hilferty approximation | No scipy dependency needed; accurate to <0.5% for df≥2 (our minimum) |
| 90% as default confidence | Industry standard for dogfood/validation; 95%+ is for safety claims |
| Drives × hours as intensity model | Matches Applied Car test operations cadence |

---

## Notes on Applied Car Context
- **Stranding Metric** (MTBF): time between any failure that stops or strands a drive
- **Bootup Metric** (MCBF): MCBF = success rate of system startup cycles (separate formula — binomial, not exponential)
- Vehicle = **Greyson** for testing (Jade reserved for Investor Day / showcase)
- Q1 deadline: March 31, 2026
- If metrics are adjusted, always document: new value, confidence level, test hours, number of failures observed

---

## Related Jira Tickets
- **AVP-47724**: Reliability metric definition
- **AVP-47821**: Performance metric test plan (2–3 weeks vehicle time)
- **AVP-47829**: Applied Car Validation (broader scope: 81 items, ~11 working days)
- **AVP-48136**: Safety and Regulatory tests epic
- **AVP-38693**: Road Legal Safety Activity: Driving Macans
