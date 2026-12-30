#-- =========================================
-- PROJECT: Goldman Sachs Loan Risk Analysis
-- TOOL: MySQL
-- OBJECTIVE: Analyse loan portfolio,
-- identify risk factors and bad loan trends.
-- =========================================

# Data Base selection is gold 
-- =========================================

#Data cleaning and modifying  part 
create database gold;
set SQL_SAFE_UPDATES = 0;
update loan 
SET term =trim(replace(term,"s",""));
alter table loan 
modify column term int;
alter table loan 
modify column issue_year int;
describe loan;
alter table loan 
add column issue_d2 date ;
UPDATE loan
SET issue_date = STR_TO_DATE(
    CONCAT(
        '20',
        RIGHT(TRIM(issue_d), 2),
        '-',
        CASE LEFT(TRIM(issue_d), 3)
            WHEN 'Jan' THEN '01'
            WHEN 'Feb' THEN '02'
            WHEN 'Mar' THEN '03'
            WHEN 'Apr' THEN '04'
            WHEN 'May' THEN '05'
            WHEN 'Jun' THEN '06'
            WHEN 'Jul' THEN '07'
            WHEN 'Aug' THEN '08'
            WHEN 'Sep' THEN '09'
            WHEN 'Oct' THEN '10'
            WHEN 'Nov' THEN '11'
            WHEN 'Dec' THEN '12'
        END,
        '-01'
    ),
    '%Y-%m-%d'
);  
set SQL_SAFE_UPDATES = 1;





#tables 
select * from customers;
select * from loan;
select * from state_region;
#table info
describe customers;
 describe loan;
describe loan_purposes;
describe state_region;

#bad_loan_rate 
select SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate from loan ;




-- question1 
-- Customer demographics by region. For each region,
--  return the number of unique customers, their average annual income,
--  and the share of their loans graded A–B (prime) and E–G (sub-prime). 
-- Rank the regions by prime share. 


SELECT DISTINCT
    COUNT(c.customer_id) total_unique_customers,
    ROUND(AVG(c.annual_inc)) average_inc,r.region
FROM
    customers as c join loan as l  using(customer_id) join  state_region as r  using(state) group by region;
    
select distinct grade , (count(grade)over (partition by grade)/count(loan_id)over())*100 as percentage_shared from loan ;

select distinct (sum(case when grade in ("a","b") then 1 else 0 end)over()/count(loan_id)over())*100 as prime_loans_share ,
 (sum(case when grade in ("e","g","f") then 1 else 0 end)over()/count(loan_id)over())*100 as sub_prime_loans_share from loan ;


with a as (select region,count(loan_id) as total_loans from loan join state_region using(state) where grade in ("a","b") group by 1 )
select * ,dense_rank()over( order by total_loans desc) as rankk from a ;






-- question no 2 
-- Portfolio health. Return the count and percentage of loans in each loan_status. Then calculate the bad-loan rate on all loans and on resolved loans,
--  and explain in one line why the two numbers differ. 

select distinct loan_status ,count(loan_status) over ( partition by loan_status) as count,
 (count(loan_status) over ( partition by loan_status)/count(loan_id)over())*100 as percentage from loan;

SELECT 
    SUM(CASE
        WHEN loan_status IN ('Charged Off' , 'Default') THEN 1
        ELSE 0
    END)*100 / COUNT(loan_status) AS bad_loan_rate
FROM
    loan;

SELECT 
    (SUM(CASE
        WHEN loan_status IN ('Charged Off' , 'Default') THEN 1
        ELSE 0
    END) / SUM(CASE
        WHEN loan_status IN ('Charged Off' , 'Default', 'Fully Paid') THEN 1
        ELSE 0
    END))*100 AS bad_loan_rate_cons_only_resolved
FROM
    loan;
#repayment rate 
SELECT 
    SUM(CASE
        WHEN loan_status = 'Fully Paid' THEN 1
        ELSE 0
    END)*100 / SUM(CASE
        WHEN loan_status IN ('Charged Off' , 'Default', 'Fully Paid') THEN 1
        ELSE 0
    END) AS repayment_rate
FROM
    loan;




#question no 3 
-- High-risk loan identification. Flag each loan as High, Medium or Low risk using a CASE rule that combines grade (E–G), 
-- income (bottom income band) and loan size (above $20,000) or PTI (above 15%). Return the count, 
-- total funded amount and actual bad-loan rate for each flag, 
-- to show whether the rule really separates risk. 



WITH a AS (
    SELECT
        customer_id,loan_id,grade,loan_amount,annual_inc,installment,funded_amount,loan_status,

        CASE
            WHEN
                (CASE WHEN grade IN ('E','F','G') THEN 1 ELSE 0 END) +
                (CASE WHEN loan_amount > 20000 THEN 1 ELSE 0 END) +
                (CASE WHEN annual_inc <= 30000 or (annual_inc >0 and (installment*12 / (annual_inc) * 100) >15 )then 1 else 0 end )=3
                
                    THEN 
             'High Risk'

            WHEN
                (CASE WHEN grade IN ('E','F','G') THEN 1 ELSE 0 END) +
                (CASE WHEN loan_amount > 20000 THEN 1 ELSE 0 END) +
                (CASE WHEN annual_inc <= 30000 or
                (annual_inc > 0 AND
                    (installment*12 / (annual_inc)) * 100 > 15) then 1 else 0 end )>=1
                    
            THEN 'Medium Risk'

            ELSE 'Low Risk'
            END  as  risk_category

    FROM customers
    JOIN loan USING (customer_id)
)

SELECT
    risk_category,
    COUNT(loan_id) AS total_count,
    SUM(funded_amount) AS total_funded_amount,

    SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate

FROM a
GROUP BY risk_category;









-- question 4
-- Loan performance by state. Among states with at least 500 loans, 
-- find the 5 with the lowest bad-loan rate and the 5 with the highest.
-- Compare their average loan amount and average interest rate,
-- and say whether riskier states are being charged more. 


with a as (select state , avg(funded_amount) as avg_funded_min , avg(int_rate)as avg_int_rate_min, count(loan_id) ,  SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate   from loan  group by state having count(loan_id)>500 order by bad_loan_rate asc   limit 5)
    select *,avg(avg_funded_min)over(),avg(avg_int_rate_min)over() from a ;
   
  #4 part2  
   with a as (select state , avg(funded_amount) avg_funded_max , avg(int_rate)as avg_int_max  , count(loan_id) ,  SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate   from loan  group by state having count(loan_id)>500 order by bad_loan_rate desc   limit 5 )
    select * , avg(avg_funded_max) over(),avg(avg_int_max) over() from a ;
   
   
   
   
   
   
  --  #question 5 
--    Yearly loan growth. Return total loans and total funded amount per issue year,
--    with year-over-year growth % from a window function (LAG). 
--    Then find the loan purposes with the fastest growth in funded amount between 2015 and 2019. 


   SELECT 
    *
FROM
    loan;
SELECT 
    issue_year, COUNT(loan_id), SUM(funded_amount)
FROM
    loan
GROUP BY 1; 
   
   #5 part 2 
   with a as (select issue_year ,sum(funded_amount) as total_amount from loan group by 1  ),
   b as (select *,lag(total_amount,1) over(order by issue_year) as previous_year from a )
   select * , ((total_amount-previous_year)/previous_year)*100 as year_over_year_p from b;
   
   #5 part 3 
   SELECT 
    issue_year,
    purpose,
    SUM(funded_amount) AS total_amount_funded
FROM
    loan
WHERE
    issue_year BETWEEN 2015 AND 2019
GROUP BY 1 , 2 order by total_amount_funded desc;
with a as (select issue_year ,purpose , sum(funded_amount) as total_amount_funded
    from loan where issue_year between 2015 and 2019 group by 1,2 ),
   b as ( select *,  rank()over(partition by issue_year  order by total_amount_funded desc ) as rankk from a )
   select * from b where rankk = 1 ;
   
   
   
   
   
   
   
   #question no 6 
   -- Borrower profile and repayment. Since each customer has only one loan, profile borrowers instead: by home_ownership and by verification_status,
--    return loan count, average loan amount, repayment rate and bad-loan rate. 
--    Explain why verified-income borrowers show a higher bad-loan rate than unverified ones. 


  
   select home_ownership , count(loan_id) as total_loans  ,round(avg(funded_amount),2) as avg_loan_amount,SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate,
    round(nullif(sum(case when loan_status ="Fully_Paid" then 1 else 0 end)*100/sum(case when loan_status
    in("fully_paid","Charged Off", "Default") then 1 else 0 end),0),2)as repayment_rate 
    from customers join loan using(customer_id) group by 1 ;
    
    #6 part 2 
    select verification_status , count(loan_id) as total_loans 
    ,round(avg(funded_amount),2) as avg_loan_amount,SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate,
    sum(case when
    loan_status ="Fully_Paid" then 1 else 0 end)/nullif(sum(case when loan_status in("Fully_Paid","Charged Off", "Default")
    then 1 else 0 end), 0) as repayment_rate 
    from customers join loan using(customer_id) group by 1 ;
    
   
   
   
   #question no 7 
   -- Interest rate analysis. Calculate the average interest rate by grade, by purpose and by region.
--    Then put average interest rate next to bad-loan rate for each grade, and say whether pricing rises in line with risk. 

#q7 part 1
    select purpose  ,avg(int_rate ) as avg_rate from  loan  group by 1;
    
    select REGION  ,avg(int_rate ) as avg_rate from loan join state_region  using (state) group by 1;
    select grade ,avg(int_rate ) as avgr from loan group by 1 ;
    
    
    
    
   
   #7 part 2 
   select grade ,round(avg(int_rate ),2) as avg_rate,SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0)*100 AS bad_loan_rate  from customers join loan using(customer_id) group by 1 ;
   
  
  
  
  
  
  
  
  #question no 8 
--   Loan purpose trends. Rank loan purposes by number of loans and by funded amount, 
-- with each purpose's bad-loan rate and share of total principal lost. 
-- Name the purposes Goldman Sachs should grow and the ones it should tighten. 

#1
   with a as (select purpose,count(loan_id) as total_loan  from loan group by 1)
   select *, rank() over (order by total_loan desc ) as rank_acc from a ;
   
   
   # part 2 
  with a as (select purpose,sum(funded_amount) as total_funded_amount  from loan group by 1 )
   select *, rank() over (order by total_funded_amount desc ) as rank_acc from a  ;
   
   
   #3
   select purpose,SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate from loan group by 1 ;
    
    
    #4 
    select purpose ,count(loan_id) count_loan, sum(funded_amount) as total_funded_amount,SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 1.0 /

    NULLIF(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),0) AS bad_loan_rate ,sum(case  when loan_status in ("Charged Off"," Default") then loan.funded_amount else 0 end ) as principal_lost ,
    round(sum(case  when loan_status in ("Charged Off"," Default") then loan.funded_amount else 0 end )*100/
    nullif(sum(sum(case  when loan_status in ("Charged Off"," Default") then loan.funded_amount else 0 end ))over(),0),2) as principal_value_lost from loan group by 1 ;
    
   
   
   
   
   
   
   #question no 9 
   -- Income vs default. Group borrowers into the five income bands and return, for each band, loan count, average loan amount,
--    average interest rate, average PTI and bad-loan rate. Describe how risk changes as income rises. 

with a as (select loan_id ,loan_status,installment, annual_inc,funded_amount,int_rate  , case when annual_inc<=120000 then "band_1" 
			     when annual_inc<=240000 then "band_2"
                 when annual_inc<=360000 then "band_3" 
                 when annual_inc<=480000 then "band_4"
                 else "band5" end as income_distribution  from customers join loan using(customer_id) )
                 select income_distribution, count(loan_id) as total_loans ,avg(funded_amount) as 
                 total_funded_amount,avg(int_rate)*100 as avg_int_rate,round(SUM(CASE
        WHEN loan_status IN ('Charged Off','Default')
        THEN 1 ELSE 0
    END) * 100 /

    SUM(CASE
        WHEN loan_status IN ('Charged Off','Default','Fully Paid')
        THEN 1 ELSE 0
    END),2) AS bad_loan_rate,avg(installment*12/annual_inc) as pti from a group by income_distribution; 
    
    
   
   
   
   
   
   #question no 10 
  --  Delinquent loan monitoring. List every currently delinquent loan (In Grace Period, Late 16–30, Late 31–120), with customer_id, state,
--    grade, loan amount, installment, PTI and status. Rank them within each state by severity (Late 31–120 first) and 
--    then by funded amount (DENSE_RANK), and return the top 10 per state plus the total amount at risk by status. 


   WITH delinquent_loans AS (
    SELECT
        loan_id,
        customer_id,
        state,
        grade,
        loan_amount,
        funded_amount,
        installment,
        ROUND(
            (installment * 12 / NULLIF(annual_inc, 0)) * 100,
            2
        ) AS pti,
        loan_status,

        CASE
            WHEN loan_status = 'Late (31-120 days)' THEN 1
            WHEN loan_status = 'Late (16-30 days)' THEN 2
            WHEN loan_status = 'In Grace Period' THEN 3
        END AS severity_rank

    FROM loan join customers using(customer_id)
    WHERE loan_status IN (
        'In Grace Period',
        'Late (16-30 days)',
        'Late (31-120 days)'
    )
),

ranked_loans AS (
    SELECT *,
        DENSE_RANK() OVER (
            PARTITION BY state
            ORDER BY severity_rank, funded_amount DESC
        ) AS state_rank

    FROM delinquent_loans
)

SELECT
    customer_id,
    state,
    grade,
    loan_amount,
    installment,
    pti,
    loan_status,
    state_rank

FROM ranked_loans
WHERE state_rank <= 10
ORDER BY state, state_rank;
 #part 2    
SELECT loan_status,
COUNT(*) AS total_delinquent_loans,
SUM(funded_amount) AS total_amount_at_risk

FROM loan WHERE loan_status IN (
    'In Grace Period',
    'Late (16-30 days)',
    'Late (31-120 days)'
)

GROUP BY loan_status
ORDER BY
    CASE
        WHEN loan_status = 'Late (31-120 days)' THEN 1
        WHEN loan_status = 'Late (16-30 days)' THEN 2
        WHEN loan_status = 'In Grace Period' THEN 3
    END;   
    
 select count(*)  from customers;
  select count(*)  from loan;
   select count(*)  from state_region;
    
    
   
    
    
    
    
    
    













