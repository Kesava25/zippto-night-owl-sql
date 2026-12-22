# Zippto Night Owl | SQL analysis

Does midnight delivery cover its costs? This MySQL 8 analysis compares night and day orders and measures how the delivery-fee waiver changed night orders per assigned user.

[Live Streamlit dashboard](https://zippto-night-owl-kesava25.streamlit.app/) · [Cleaning SQL](sql/01_load_clean.sql) · [Queries for all 12 questions](sql/02_answers.sql)

## Review the submission

| Question | Where to look |
|---|---|
| How were UTC, city aliases, duplicates and refunds handled? | [Order cleaning and cost allocation](sql/01_load_clean.sql) |
| What are the 12 answers? | [One labeled query for every question](sql/02_answers.sql) and the answer table generator below |
| Which cities and hours cover costs? | [Unit economics, audit counts and full store calendar](sql/03_audit_and_costs.sql) |
| Did the waiver lift frequency or shift daytime demand? | [Assigned-user comparisons and weekly lift](sql/04_experiment.sql) |
| How were confidence intervals and forecasts calculated? | [Statistical methods in the dashboard repository](https://github.com/Kesava25/zippto-streamlit/blob/main/prepare.py) |

## Reproduce the analysis

Extract the challenge dataset v1.1 into `data/raw/` at the repository root. Start with a fresh MySQL 8 instance with local file import enabled and no existing database named `zippto`. From the repository root, open the MySQL client with `mysql --local-infile=1 -u root -p` and run

```sql
SOURCE sql/01_load_clean.sql;
SOURCE sql/02_answers.sql;
SOURCE sql/03_audit_and_costs.sql;
SOURCE sql/04_experiment.sql;
```

The first script normalizes city names and converts UTC timestamps to IST before applying the midnight window. It deduplicates by order and status, removes tests, and associates refund amounts with the original delivery.

Night covers 00:00 up to 04:00 IST. The launch window starts on 28 September 2026 and runs for 56 nights. In the output, is_night equals 1 for night and 0 for day.

Net GMV deducts refunds. The cost sheet defines revenue as 22% of discounted GMV plus delivery fees. Contribution deducts rider, packaging and store costs. The overall and city night margins charge every enabled store for the full window. Per-order detail allocates each occupied store-night across its deliveries.

The experiment denominator includes everyone assigned to each group, including customers who never placed a night order. Compare variable margin per assigned user because both arms share fixed store costs. The adopter comparison is descriptive. The fee experiment tests the waiver, not the effect of launching night delivery.

## Generate the answer table

After loading the database, run these commands from the repository root in Bash or Windows Command Prompt. Python 3.10 or later is required.

```sh
mysql -u root -p --batch zippto < sql/02_answers.sql > answers.tsv
python answer_table.py answers.tsv
```

Open `ANSWERS.md` to see each result alongside the SQL that produced it. The generator expects the four cities and two time periods in v1.1.

## Validation

All four scripts ran on MySQL 8.0.44 with v1.1. The audit checks unmapped city names, unmatched refunds and missing assignments. Reconcile the city calendar totals to the network margin before rounding. The user-level comparison retains zero-order users, and weekly lift uses full-precision rates.
