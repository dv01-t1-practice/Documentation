#!/usr/bin/env bash
# Seeds the databases of DV01 Calc once the services have created their schemas:
# - currency_snapshots of the parsing service: the MOEX rates of the 00:00 (GMT+3) windows of 2026-12-13, 2026-12-14 and
#   2026-12-15, taken from the history of MOEX as the service would have taken them then;
# - users of the auth service: 4 administrators, whose emails are also allowed for registration.
# The emails and passwords of the administrators are ADMIN_EMAIL_<n> and ADMIN_PASSWORD_<n> of .env.
# Run it next to docker-compose.yaml after docker compose up -d. It can run again: rows that are present are skipped
set -euo pipefail
cd "$(dirname "$0")"
set -a
. ./.env
set +a

AUTH_DB_USER="${AUTH_DB_USER:-postgres}"
PARSING_DB_USER="${PARSING_DB_USER:-postgres}"

# Waits till Flyway of the service has created the table: <compose service> <user> <database> <table>
wait_for_table() {
    for _ in $(seq 90); do
        if [ "$(docker compose exec -T "$1" psql -U "$2" -d "$3" -tAc "SELECT to_regclass('public.$4') IS NOT NULL" < /dev/null 2> /dev/null)" = t ]; then
            return 0
        fi
        sleep 2
    done
    echo "Table $4 is not created in $1; check the logs of the service" >&2
    exit 1
}

# Quotes a value for SQL
sql_literal() {
    printf "'%s'" "${1//\'/\'\'}"
}

wait_for_table parsing-db "$PARSING_DB_USER" parsing_db currency_snapshots
wait_for_table auth-db "$AUTH_DB_USER" postgres allowed_emails

# A window holds the rates the service takes at 00:00 (GMT+3) of the day; a currency that already has a rate in the
# window is skipped
docker compose exec -T parsing-db psql -v ON_ERROR_STOP=1 -q -U "$PARSING_DB_USER" -d parsing_db <<'SQL'
INSERT INTO currency_snapshots (id, currency, rate_to_rub, source, relevant_at, fetched_at)
SELECT gen_random_uuid(), v.currency, v.rate_to_rub, v.source, v.relevant_at::timestamptz, v.fetched_at::timestamptz
FROM (VALUES
    ('CAD', 57.5836, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('CHF', 96.6651, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('CNY', 12.3823, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('EUR', 89.8726, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('GBP', 107.0688, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('HKD', 10.5699, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('INR', 0.89311, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('JPY', 0.51265, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('KZT', 0.1845, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('TRY', 1.6218, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('USD', 82.7937, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-13T00:00:00+03:00'),
    ('AMD', 0.23039, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-13T00:00:00+03:00'),
    ('BYN', 27.2622, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-13T00:00:00+03:00'),
    ('KGS', 1.014913, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-13T00:00:00+03:00'),
    ('UZS', 0.0055925, 'MOEX_CETS_TOM', '2026-12-07T23:59:59+03:00', '2026-12-13T00:00:00+03:00'),
    ('CAD', 57.5836, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('CHF', 96.6651, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('CNY', 12.3823, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('EUR', 89.8726, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('GBP', 107.0688, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('HKD', 10.5699, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('INR', 0.89311, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('JPY', 0.51265, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('KZT', 0.1845, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('TRY', 1.6218, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('USD', 82.7937, 'MOEX_INDICATIVE_RATE', '2026-12-11T19:00:00+03:00', '2026-12-14T00:00:00+03:00'),
    ('AMD', 0.23039, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-14T00:00:00+03:00'),
    ('BYN', 27.2622, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-14T00:00:00+03:00'),
    ('KGS', 1.014913, 'MOEX_CETS_TOM', '2026-12-11T23:59:59+03:00', '2026-12-14T00:00:00+03:00'),
    ('UZS', 0.0055925, 'MOEX_CETS_TOM', '2026-12-07T23:59:59+03:00', '2026-12-14T00:00:00+03:00'),
    ('CAD', 58.0905, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('CHF', 96.5554, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('CNY', 12.381, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('EUR', 90.3273, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('GBP', 107.9086, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('HKD', 10.6563, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('INR', 0.9062, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('JPY', 0.51666, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('KZT', 0.184, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('TRY', 1.6348, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('USD', 83.4818, 'MOEX_INDICATIVE_RATE', '2026-12-14T19:00:00+03:00', '2026-12-15T00:00:00+03:00'),
    ('AMD', 0.231181, 'MOEX_CETS_TOM', '2026-12-14T23:59:59+03:00', '2026-12-15T00:00:00+03:00'),
    ('BYN', 27.3025, 'MOEX_CETS_TOM', '2026-12-14T23:59:59+03:00', '2026-12-15T00:00:00+03:00'),
    ('KGS', 0.981954, 'MOEX_CETS_TOM', '2026-12-14T23:59:59+03:00', '2026-12-15T00:00:00+03:00'),
    ('UZS', 0.00539975, 'MOEX_CETS_TOM', '2026-12-14T23:59:59+03:00', '2026-12-15T00:00:00+03:00')
) AS v (currency, rate_to_rub, source, relevant_at, fetched_at)
WHERE NOT EXISTS (
    SELECT 1
    FROM currency_snapshots c
    WHERE c.currency = v.currency
      AND c.fetched_at >= v.fetched_at::timestamptz
      AND c.fetched_at < v.fetched_at::timestamptz + INTERVAL '1 day'
);
SQL

admins=""
for n in 1 2 3 4; do
    email_key="ADMIN_EMAIL_$n"
    password_key="ADMIN_PASSWORD_$n"
    email="${!email_key:?$email_key is not set in .env}"
    password="${!password_key:?$password_key is not set in .env}"
    admins+="${admins:+,}($(sql_literal "$email"), $(sql_literal "$password"))"
done

# As the auth service does, emails of the account and of the allowed email are in lower case, passwords are hashed
# with bcrypt. pgcrypto is needed only here
docker compose exec -T auth-db psql -v ON_ERROR_STOP=1 -q -U "$AUTH_DB_USER" -d postgres <<SQL
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TEMPORARY TABLE admins (email VARCHAR, password VARCHAR) ON COMMIT DROP;
INSERT INTO admins (email, password) VALUES $admins;
INSERT INTO users (id, email, password, role)
SELECT gen_random_uuid(), lower(trim(email)), crypt(password, gen_salt('bf', 10)), 'ADMIN'
FROM admins
ON CONFLICT (email) DO NOTHING;
INSERT INTO allowed_emails (id, email, created_at)
SELECT gen_random_uuid(), lower(trim(email)), now() AT TIME ZONE 'UTC'
FROM admins
ON CONFLICT (email) DO NOTHING;
DROP EXTENSION pgcrypto;
COMMIT;
SQL

echo "Currency snapshots by window:"
docker compose exec -T parsing-db psql -U "$PARSING_DB_USER" -d parsing_db -c "SELECT (fetched_at AT TIME ZONE 'Europe/Moscow')::date AS window, count(*) AS currencies FROM currency_snapshots GROUP BY 1 ORDER BY 1" < /dev/null
echo "Administrators:"
docker compose exec -T auth-db psql -U "$AUTH_DB_USER" -d postgres -c "SELECT email, role FROM users WHERE role = 'ADMIN' ORDER BY email" < /dev/null
