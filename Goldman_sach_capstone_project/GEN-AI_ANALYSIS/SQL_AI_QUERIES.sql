WITH loan_risk AS (
    SELECT
        loan_id,
        funded_amount,
        loan_status,
        CASE
            WHEN grade IN ('E', 'F', 'G')
                 AND annual_inc < 45000
                 AND (loan_amount > 20000
                      OR (installment * 12 / NULLIF(annual_inc, 0)) * 100 > 15)
            THEN 'High'

            WHEN grade IN ('E', 'F', 'G')
                 OR annual_inc < 45000
                 OR loan_amount > 20000
                 OR (installment * 12 / NULLIF(annual_inc, 0)) * 100 > 15
            THEN 'Medium'

            ELSE 'Low'
        END AS risk_flag,

        CASE
            WHEN loan_status IN ('Charged Off', 'Default') THEN 1
            ELSE 0
        END AS bad_loan,

        CASE
            WHEN loan_status IN ('Fully Paid', 'Charged Off', 'Default') THEN 1
            ELSE 0
        END AS resolved_loan

    FROM loan join customers using(customer_id)#did only one change here i only joined this and the query ran and gave the correct ans 
)

SELECT
    risk_flag,
    COUNT(*) AS total_loans,
    SUM(funded_amount) AS total_funded_amount,
    ROUND(
        SUM(bad_loan) * 100.0 /
        NULLIF(SUM(resolved_loan), 0), 2
    ) AS actual_bad_loan_rate

FROM loan_risk
GROUP BY risk_flag
ORDER BY
    CASE risk_flag
        WHEN 'High' THEN 1
        WHEN 'Medium' THEN 2
        WHEN 'Low' THEN 3
    END;
    
    
    
    
 SELECT
    grade,
    ROUND(AVG(int_rate) * 100, 2) AS avg_interest_rate,

    ROUND(
        SUM(
            CASE
                WHEN loan_status IN ('Charged Off', 'Default')
                THEN 1 ELSE 0
            END
        ) * 100.0 /
        NULLIF(
            SUM(
                CASE
                    WHEN loan_status IN ('Fully Paid', 'Charged Off', 'Default')
                    THEN 1 ELSE 0
                END
            ), 0
        ), 2
    ) AS bad_loan_rate

FROM loan
GROUP BY grade
ORDER BY grade; 

SELECT
    purpose,
    COUNT(*) AS total_loans,
    ROUND(AVG(int_rate) * 100, 2) AS avg_interest_rate

FROM loan
GROUP BY purpose
ORDER BY avg_interest_rate DESC;

SELECT
    region,
    COUNT(*) AS total_loans,
    ROUND(AVG(int_rate) * 100, 2) AS avg_interest_rate

FROM loan join state_region using(state)
GROUP BY region
ORDER BY avg_interest_rate DESC; 


WITH purpose_summary AS (
    SELECT
        purpose,

        COUNT(*) AS total_loans,

        SUM(funded_amount) AS total_funded_amount,

        SUM(
            CASE
                WHEN loan_status IN ('Charged Off', 'Default')
                THEN 1 ELSE 0
            END
        ) AS bad_loans,

        SUM(
            CASE
                WHEN loan_status IN ('Fully Paid', 'Charged Off', 'Default')
                THEN 1 ELSE 0
            END
        ) AS resolved_loans,

        SUM(
            CASE
                WHEN loan_status IN ('Charged Off', 'Default')
                THEN funded_amount ELSE 0
            END
        ) AS principal_lost

    FROM loan
    GROUP BY purpose
),

purpose_metrics AS (
    SELECT
        *,
        ROUND(
            bad_loans * 100.0 /
            NULLIF(resolved_loans, 0), 2
        ) AS bad_loan_rate

    FROM purpose_summary
)

SELECT
    purpose,
    total_loans,
    RANK() OVER (ORDER BY total_loans DESC) AS loan_count_rank,

    total_funded_amount,
    RANK() OVER (ORDER BY total_funded_amount DESC) AS funded_amount_rank,

    bad_loan_rate,
    principal_lost,

    ROUND(
        principal_lost * 100.0 /
        NULLIF(SUM(principal_lost) OVER (), 0), 2
    ) AS share_of_total_principal_lost

FROM purpose_metrics
ORDER BY funded_amount_rank; 