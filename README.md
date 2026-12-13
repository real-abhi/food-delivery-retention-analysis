# Food Delivery Retention: A Business Analyst Case Study

**Business question:** Why are new customers not placing a second order, and what should the company do about it?

**Role played:** Business Analyst at a food delivery company.
**Tools:** Excel, SQL (SQLite), dashboard (HTML), Word-style BRD, presentation deck.
**Data:** Simulated for learning (5,000 customers, 10,589 orders, 617 complaints, Dec 2025 to Nov 2026). Not from any real company.

## Headline result

The 30-day repeat-order rate of new customers fell from **44.2% to 38.9%**, starting with July signups. The drop is concentrated in the **East and South zones**, where delivery times rose by 8 to 14 minutes and cancellations doubled. In East, repeat rate fell from 41.6% to 25.8%.

**Recommendation:** rider incentive in East and South, a delay warning with an automatic credit for late first orders, and an A/B test of the July fee change.
**Business case:** cost Rs 3.15 lakh; net benefit Rs 0.5 to 4.1 lakh across scenarios; break-even if 44% of the lost repeat rate is won back.

## What is in this project

| Step | Deliverable | File |
|---|---|---|
| 1 | Problem statement, KPIs, stakeholders, questions, scope | Project Brief (document) |
| 2 | Dataset, data dictionary, data quality log | `food_delivery_dataset.xlsx`, `customers.csv`, `orders.csv`, `complaints.csv` |
| 3 | SQL cleaning and analysis | `step3_cleaning_and_analysis.sql`, `orders_clean.csv` |
| 4 | Current and proposed process maps | Dashboard page and BRD section 5 |
| 5 | BRD, requirements, user stories, A/B test design | Findings and BRD document |
| 6 | Dashboard | `retention_dashboard.html` |
| 7 | Business case model with scenarios | `business_case_model.xlsx` |
| 8 | Executive summary and 5-slide deck | BRD section 1 and the executive deck |
| 9 | This README | `README.md` |

## Method in five lines

1. Defined the KPI (30-day repeat rate) and mapped stakeholders.
2. Found and fixed 4 data quality problems (duplicates, inconsistent labels, impossible values, missing zones).
3. Used SQL (`JOIN`, `CASE`, window functions, `GROUP BY`) to compare customers before and after June.
4. Tested hypotheses: delivery time, cancellations, fees, coupons, channels.
5. Turned findings into requirements, user stories, a business case and an A/B test plan.

## Limitations 

- Data is simulated, so figures are illustrative; the method is the point.
- Fee and coupon effects are correlations, which is why an A/B test is recommended.
- Several business case inputs are labeled assumptions to confirm with Finance, Ops and Tech.

