# Zippto Night Owl | SQL analysis

Does midnight delivery cover its costs? This MySQL 8 analysis compares night and day orders and measures how the delivery-fee waiver changed night orders per assigned user.

[Live Streamlit dashboard](https://zippto-night-owl-kesava25.streamlit.app/) · [Cleaning SQL](sql/01_load_clean.sql) · [Queries for all 12 questions](sql/02_answers.sql)

## Reproduce the analysis

Extract the challenge dataset v1.1 into `data/raw/` at the repository root. Start with a fresh MySQL 8 instance with local file import enabled and no existing database named `zippto`. From the repository root, open the MySQL client with `mysql --local-infile=1 -u root -p` and run

```sql
SOURCE sql/01_load_clean.sql;
SOURCE sql/02_answers.sql;
```

The first script normalizes city names and converts UTC timestamps to IST before applying the midnight window. It deduplicates by order and status, removes tests, and associates refund amounts with the original delivery.

The second script returns the answers, the city and hour-band cost breakdown, and the audit counts. Night covers 00:00 up to 04:00 IST. The launch window starts on 28 September 2026 and runs for 56 nights. In the output, is_night equals 1 for night and 0 for day.

Net GMV deducts refunds. The cost sheet defines revenue as 22% of discounted GMV plus delivery fees. Contribution deducts rider, packaging and store costs. The overall and city night margins charge every enabled store for the full window. Per-order detail allocates each occupied store-night across its deliveries.

The experiment denominator includes everyone assigned to each group, including customers who never placed a night order.
