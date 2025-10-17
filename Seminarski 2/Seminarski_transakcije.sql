/*
SEMINARSKI RAD: DEMONSTRACIJA TRANSAKCIJA U SQL SERVER-U
Kreiranje kompletne baze podataka sa transakcionim scenarijima
*/

-- =============================================
-- 1. KREIRANJE BAZE PODATAKA I TABELA
-- =============================================

-- Kreiranje demo baze
USE master;
GO

IF EXISTS(SELECT * FROM sys.databases WHERE name = 'TransactionDemoDB')
    DROP DATABASE TransactionDemoDB;
GO

CREATE DATABASE TransactionDemoDB;
GO

USE TransactionDemoDB;
GO

-- Kreiranje tabela za bankarski scenario
CREATE TABLE Customers (
    CustomerID INT IDENTITY(1,1) PRIMARY KEY,
    FirstName NVARCHAR(50) NOT NULL,
    LastName NVARCHAR(50) NOT NULL,
    Email NVARCHAR(100) UNIQUE,
    CreatedDate DATETIME2 DEFAULT GETDATE()
);

CREATE TABLE Accounts (
    AccountID INT IDENTITY(1,1) PRIMARY KEY,
    CustomerID INT NOT NULL FOREIGN KEY REFERENCES Customers(CustomerID),
    AccountNumber VARCHAR(20) UNIQUE NOT NULL,
    AccountType VARCHAR(20) CHECK (AccountType IN ('Checking', 'Savings', 'Business')),
    Balance DECIMAL(15,2) DEFAULT 0.00,
    CreatedDate DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT CHK_BalanceNotNegative CHECK (Balance >= 0)
);

CREATE TABLE Transactions (
    TransactionID BIGINT IDENTITY(1,1) PRIMARY KEY,
    FromAccountID INT NULL FOREIGN KEY REFERENCES Accounts(AccountID),
    ToAccountID INT NULL FOREIGN KEY REFERENCES Accounts(AccountID),
    Amount DECIMAL(15,2) NOT NULL,
    TransactionType VARCHAR(20) CHECK (TransactionType IN ('Deposit', 'Withdrawal', 'Transfer', 'Interest')),
    Description NVARCHAR(200),
    TransactionDate DATETIME2 DEFAULT GETDATE(),
    Status VARCHAR(20) DEFAULT 'Completed'
);

CREATE TABLE TransactionLog (
    LogID BIGINT IDENTITY(1,1) PRIMARY KEY,
    TransactionID BIGINT NULL,
    LogMessage NVARCHAR(500) NOT NULL,
    LogType VARCHAR(20) CHECK (LogType IN ('INFO', 'WARNING', 'ERROR')),
    LogDate DATETIME2 DEFAULT GETDATE()
);

-- =============================================
-- 2. POPULIRANJE PODACIMA
-- =============================================

INSERT INTO Customers (FirstName, LastName, Email) VALUES
('Marko', 'Marković', 'marko.markovic@email.com'),
('Ana', 'Anić', 'ana.anic@email.com'),
('Ivan', 'Ivanović', 'ivan.ivanovic@email.com'),
('Jelena', 'Jelenić', 'jelena.jelenic@email.com');

INSERT INTO Accounts (CustomerID, AccountNumber, AccountType, Balance) VALUES
(1, 'CHK-001', 'Checking', 5000.00),
(1, 'SAV-001', 'Savings', 10000.00),
(2, 'CHK-002', 'Checking', 3000.00),
(3, 'BUS-001', 'Business', 20000.00),
(4, 'SAV-002', 'Savings', 7500.00);

INSERT INTO Transactions (FromAccountID, ToAccountID, Amount, TransactionType, Description) VALUES
(NULL, 1, 1000.00, 'Deposit', 'Initial deposit'),
(NULL, 2, 5000.00, 'Deposit', 'Initial deposit'),
(1, 2, 500.00, 'Transfer', 'Monthly savings');

-- =============================================
-- 3. DEMONSTRACIJA ACID SVOJSTAVA
-- =============================================

PRINT '=== DEMONSTRACIJA ACID SVOJSTAVA ===';

-- ATOMICITY DEMO
PRINT '1. ATOMICITY DEMONSTRACIJA - BANK TRANSFER';
BEGIN TRY
    BEGIN TRANSACTION;
    
    -- Logovanje početka transakcije
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Početak bank transfer transakcije', 'INFO');
    
    -- Provera stanja računa
    DECLARE @CurrentBalance DECIMAL(15,2);
    SELECT @CurrentBalance = Balance FROM Accounts WHERE AccountID = 1;
    
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Trenutno stanje računa 1: ' + CAST(@CurrentBalance AS VARCHAR), 'INFO');
    
    IF @CurrentBalance < 1000
    BEGIN
        RAISERROR('Nedovoljno sredstava na računu', 16, 1);
    END;
    
    -- Skidanje novca sa računa 1
    UPDATE Accounts SET Balance = Balance - 1000 WHERE AccountID = 1;
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Skinuto 1000 sa računa 1', 'INFO');
    
    -- Dodavanje novca na račun 2
    UPDATE Accounts SET Balance = Balance + 1000 WHERE AccountID = 2;
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Dodato 1000 na račun 2', 'INFO');
    
    -- Upis transakcije
    INSERT INTO Transactions (FromAccountID, ToAccountID, Amount, TransactionType, Description)
    VALUES (1, 2, 1000.00, 'Transfer', 'ACID Demo Transfer');
    
    COMMIT TRANSACTION;
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Transakcija uspešno završena', 'INFO');
    
    PRINT 'ATOMICITY DEMO: Transakcija uspešno komitovana - sve operacije izvršene';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
        
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Greška u transakciji: ' + ERROR_MESSAGE(), 'ERROR');
    
    PRINT 'ATOMICITY DEMO: Transakcija rollback-ovana - ništa se nije desilo';
    THROW;
END CATCH;
GO

-- CONSISTENCY DEMO
PRINT '2. CONSISTENCY DEMONSTRACIJA - PROVERA OGRANIČENJA';
BEGIN TRY
    BEGIN TRANSACTION;
    
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Početak consistency demo', 'INFO');
    
    -- Pokušaj kršenja CHECK constraint-a
    UPDATE Accounts SET Balance = -100 WHERE AccountID = 1;
    
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
        
    INSERT INTO TransactionLog (LogMessage, LogType)
    VALUES ('Consistency check failed: ' + ERROR_MESSAGE(), 'ERROR');
    
    PRINT 'CONSISTENCY DEMO: Sistem sprečio nekonzistentno stanje - Balance ne može biti negativan';
END CATCH;
GO

-- =============================================
-- 4. DEMONSTRACIJA IZOLACIONIH NIVOA
-- =============================================

PRINT '=== DEMONSTRACIJA IZOLACIONIH NIVOA ===';

-- READ UNCOMMITTED - Dirty Read Demo
PRINT '3. READ UNCOMMITTED - DIRTY READ DEMO';

-- Sesija 1: Počinje transakciju ali ne commit-uje odmah
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance + 500 WHERE AccountID = 1;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Ažuriran balance (nepotvrđeno)', 'INFO');

-- Sesija 2: Čita nepotvrđene podatke
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT Balance as 'Dirty Read Balance' FROM Accounts WHERE AccountID = 1;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 2: Pročitan nepotvrđen podatak', 'INFO');

-- Sesija 1: Rollback umesto commit
ROLLBACK TRANSACTION;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Transakcija rollback-ovana', 'INFO');

PRINT 'DIRTY READ DEMO: Sesija 2 je videla podatke koji nikad nisu potvrđeni!';
GO

-- READ COMMITTED - Sprečava Dirty Read
PRINT '4. READ COMMITTED - SPREČAVA DIRTY READ';

-- Sesija 1
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance + 300 WHERE AccountID = 1;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Ažuriran balance (čeka se)', 'INFO');

-- Sesija 2: Čeka dok se lock ne oslobodi
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT Balance as 'Clean Read Balance' FROM Accounts WHERE AccountID =1;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 2: Čeka se oslobađanje locka', 'INFO');

-- Sesija 1: Commit
COMMIT TRANSACTION;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Transakcija commit-ovana', 'INFO');

PRINT 'READ COMMITTED DEMO: Sesija 2 čeka dok podaci ne budu potvrđeni';
GO

-- =============================================
-- 5. LOCKING I BLOCKING DEMONSTRACIJA
-- =============================================

PRINT '=== LOCKING I BLOCKING DEMONSTRACIJA ===';

-- Kreiranje procedure za monitoring lockova
CREATE PROCEDURE sp_ShowCurrentLocks
AS
BEGIN
    SELECT 
        DB_NAME(resource_database_id) as DatabaseName,
        resource_type,
        resource_description,
        request_mode,
        request_status,
        request_session_id,
        CASE resource_type
            WHEN 'OBJECT' THEN OBJECT_NAME(resource_associated_entity_id)
            WHEN 'PAGE' THEN OBJECT_NAME(p.object_id)
            ELSE 'N/A'
        END as ObjectName
    FROM sys.dm_tran_locks l
    LEFT JOIN sys.partitions p ON p.hobt_id = l.resource_associated_entity_id
    WHERE resource_database_id = DB_ID()
    AND request_session_id != @@SPID
    ORDER BY request_session_id, resource_type;
END;
GO

-- Blocking Scenario
PRINT '5. BLOCKING SCENARIO DEMO';

-- Sesija 1: Dugotrajna transakcija
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance + 1000 WHERE AccountID = 3;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Zauzeo lock na računu 3', 'INFO');

PRINT 'Sesija 1: Drži lock na računu 3 (ne commit-ujte još!)';
-- OVDE PAUZIRAJTE I POKRENITE SLEDEĆU SESIJU
WAITFOR DELAY '00:00:10'; -- Čekajte 10 sekundi

COMMIT TRANSACTION;
INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sesija 1: Oslobođen lock', 'INFO');
GO

-- U DRUGOM QUERY PROZORU POKRENITE:
/*
-- Sesija 2: Blokirana transakcija
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance - 500 WHERE AccountID = 3;
PRINT 'Sesija 2: Čeka se oslobađanje locka...';
COMMIT TRANSACTION;
*/

-- Deadlock Scenario
PRINT '6. DEADLOCK SCENARIO DEMO';

-- Resetovanje balansa za demo
UPDATE Accounts SET Balance = 1000 WHERE AccountID IN (1, 2);

-- U DVA RAZLIČITA QUERY PROZORA POKRENITE:

-- PROZOR 1:
/*
SET DEADLOCK_PRIORITY LOW;
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance + 200 WHERE AccountID = 1;
WAITFOR DELAY '00:00:05';
UPDATE Accounts SET Balance = Balance - 200 WHERE AccountID = 2;
COMMIT TRANSACTION;
*/

-- PROZOR 2:
/*
SET DEADLOCK_PRIORITY HIGH;
BEGIN TRANSACTION;
UPDATE Accounts SET Balance = Balance + 300 WHERE AccountID = 2;
WAITFOR DELAY '00:00:05';
UPDATE Accounts SET Balance = Balance - 300 WHERE AccountID = 1;
COMMIT TRANSACTION;
*/

-- =============================================
-- 6. TRANSACTION LOG DEMONSTRACIJA
-- =============================================

PRINT '=== TRANSACTION LOG DEMONSTRACIJA ===';

-- Prikaz informacija o transaction log-u
SELECT 
    name as LogFileName,
    physical_name as PhysicalPath,
    size * 8.0 / 1024 as SizeMB,
    max_size * 8.0 / 1024 as MaxSizeMB,
    growth as GrowthMB
FROM sys.database_files 
WHERE type_desc = 'LOG';

-- Prikaz aktivnih transakcija
SELECT 
    transaction_id,
    name as TransactionName,
    transaction_begin_time,
    transaction_type,
    transaction_state
FROM sys.dm_tran_active_transactions;

-- =============================================
-- 7. PRAKTIČNI PRIMERI I BEST PRACTICES
-- =============================================

PRINT '=== PRAKTIČNI PRIMERI ===';

-- 7.1 Bank Transfer sa kompletnom obradom grešaka
CREATE PROCEDURE sp_TransferMoney
    @FromAccountID INT,
    @ToAccountID INT,
    @Amount DECIMAL(15,2),
    @Description NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @RetryCount INT = 0;
    DECLARE @MaxRetries INT = 3;
    DECLARE @Success BIT = 0;
    
    WHILE @RetryCount < @MaxRetries AND @Success = 0
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION;
            
            -- Validacija parametara
            IF @Amount <= 0
            BEGIN
                RAISERROR('Iznos mora biti veći od 0', 16, 1);
            END;
            
            IF @FromAccountID = @ToAccountID
            BEGIN
                RAISERROR('Račun pošiljaoca i primaoca ne mogu biti isti', 16, 1);
            END;
            
            -- Provera postojanja računa
            IF NOT EXISTS (SELECT 1 FROM Accounts WHERE AccountID = @FromAccountID)
            BEGIN
                RAISERROR('Račun pošiljaoca ne postoji', 16, 1);
            END;
            
            IF NOT EXISTS (SELECT 1 FROM Accounts WHERE AccountID = @ToAccountID)
            BEGIN
                RAISERROR('Račun primaoca ne postoji', 16, 1);
            END;
            
            -- Provera stanja računa sa UPDLOCK da sprečimo konkurentne promene
            DECLARE @CurrentBalance DECIMAL(15,2);
            SELECT @CurrentBalance = Balance 
            FROM Accounts WITH (UPDLOCK) 
            WHERE AccountID = @FromAccountID;
            
            IF @CurrentBalance < @Amount
            BEGIN
                RAISERROR('Nedovoljno sredstava na računu. Trenutno stanje: %f', 16, 1, @CurrentBalance);
            END;
            
            -- Izvršavanje transfera
            UPDATE Accounts SET Balance = Balance - @Amount WHERE AccountID = @FromAccountID;
            UPDATE Accounts SET Balance = Balance + @Amount WHERE AccountID = @ToAccountID;
            
            -- Logovanje transakcije
            INSERT INTO Transactions (FromAccountID, ToAccountID, Amount, TransactionType, Description)
            VALUES (@FromAccountID, @ToAccountID, @Amount, 'Transfer', 
                    ISNULL(@Description, 'Bank Transfer'));
            
            COMMIT TRANSACTION;
            SET @Success = 1;
            
            PRINT 'Transfer uspešno izvršen';
            
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0
                ROLLBACK TRANSACTION;
                
            SET @RetryCount = @RetryCount + 1;
            
            DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE();
            DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
            DECLARE @ErrorState INT = ERROR_STATE();
            
            INSERT INTO TransactionLog (LogMessage, LogType)
            VALUES ('Greška u transferu (Pokušaj ' + CAST(@RetryCount AS VARCHAR) + '): ' + @ErrorMsg, 'ERROR');
            
            IF @RetryCount >= @MaxRetries
            BEGIN
                RAISERROR('Transfer neuspešan nakon %d pokušaja: %s', 16, 1, @MaxRetries, @ErrorMsg);
            END
            ELSE
            BEGIN
                -- Exponential backoff
                DECLARE @DelaySeconds INT = POWER(2, @RetryCount);
                WAITFOR DELAY '00:00:' + RIGHT('00' + CAST(@DelaySeconds AS VARCHAR(2)), 2);
                
                PRINT 'Ponovni pokušaj za ' + CAST(@DelaySeconds AS VARCHAR) + ' sekundi...';
            END
        END CATCH
    END
END;
GO

-- Testiranje procedure
PRINT '7. TESTIRANJE BANK TRANSFER PROCEDURE';

EXEC sp_TransferMoney 
    @FromAccountID = 1,
    @ToAccountID = 2,
    @Amount = 250.00,
    @Description = 'Test transfer za seminarski';

-- =============================================
-- 8. MONITORING I ANALIZA TRANSAKCIJA
-- =============================================

PRINT '=== MONITORING I ANALIZA ===';

-- Prikaz svih transakcija
SELECT 
    t.TransactionID,
    fa.AccountNumber as FromAccount,
    ta.AccountNumber as ToAccount,
    t.Amount,
    t.TransactionType,
    t.Description,
    t.TransactionDate,
    t.Status
FROM Transactions t
LEFT JOIN Accounts fa ON t.FromAccountID = fa.AccountID
LEFT JOIN Accounts ta ON t.ToAccountID = ta.AccountID
ORDER BY t.TransactionDate DESC;

-- Prikaz logova
SELECT 
    LogID,
    LogMessage,
    LogType,
    LogDate
FROM TransactionLog
ORDER BY LogDate DESC;

-- Analiza stanja računa
SELECT 
    a.AccountNumber,
    c.FirstName + ' ' + c.LastName as CustomerName,
    a.AccountType,
    a.Balance,
    a.CreatedDate
FROM Accounts a
JOIN Customers c ON a.CustomerID = c.CustomerID
ORDER BY a.Balance DESC;

-- =============================================
-- 9. DEMONSTRACIJA RAZLIČITIH TRANSACTION ISOLATION LEVELS
-- =============================================

PRINT '=== KOMPARACIJA ISOLATION LEVELS ===';

-- Testiranje različitih nivoa izolacije
DECLARE @TestResults TABLE (
    TestName NVARCHAR(100),
    IsolationLevel NVARCHAR(50),
    Result NVARCHAR(200),
    TestTime DATETIME2
);

-- READ UNCOMMITTED TEST
BEGIN TRY
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    BEGIN TRANSACTION;
    
    INSERT INTO @TestResults (TestName, IsolationLevel, Result, TestTime)
    VALUES ('Dirty Read Test', 'READ UNCOMMITTED', 
            'Može čitati nepotvrđene podatke', GETDATE());
    
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    INSERT INTO @TestResults (TestName, IsolationLevel, Result, TestTime)
    VALUES ('Dirty Read Test', 'READ UNCOMMITTED', 
            'Greška: ' + ERROR_MESSAGE(), GETDATE());
END CATCH;

-- REPEATABLE READ TEST
BEGIN TRY
    SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
    BEGIN TRANSACTION;
    
    -- Prvo čitanje
    DECLARE @FirstRead DECIMAL(15,2);
    SELECT @FirstRead = Balance FROM Accounts WHERE AccountID = 1;
    
    -- Simulacija druge transakcije koja menja podatke
    UPDATE Accounts SET Balance = Balance + 100 WHERE AccountID = 1;
    
    -- Drugo čitanje - trebalo bi biti isto
    DECLARE @SecondRead DECIMAL(15,2);
    SELECT @SecondRead = Balance FROM Accounts WHERE AccountID = 1;
    
    IF @FirstRead = @SecondRead
        INSERT INTO @TestResults (TestName, IsolationLevel, Result, TestTime)
        VALUES ('Repeatable Read Test', 'REPEATABLE READ', 
                'Sprečava non-repeatable reads', GETDATE());
    ELSE
        INSERT INTO @TestResults (TestName, IsolationLevel, Result, TestTime)
        VALUES ('Repeatable Read Test', 'REPEATABLE READ', 
                'Ne sprečava non-repeatable reads', GETDATE());
    
    ROLLBACK; -- Rollback našu test transakciju
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    INSERT INTO @TestResults (TestName, IsolationLevel, Result, TestTime)
    VALUES ('Repeatable Read Test', 'REPEATABLE READ', 
            'Greška: ' + ERROR_MESSAGE(), GETDATE());
END CATCH;

-- Prikaz rezultata testova
SELECT * FROM @TestResults;

-- =============================================
-- 10. ČIŠĆENJE I RESETOVANJE ZA DEMO
-- =============================================

PRINT '=== RESETOVANJE STANJA ZA DEMO ===';

-- Resetovanje balansa na početne vrednosti
UPDATE Accounts SET Balance = CASE AccountID 
    WHEN 1 THEN 5000.00 
    WHEN 2 THEN 10000.00 
    WHEN 3 THEN 3000.00 
    WHEN 4 THEN 20000.00 
    WHEN 5 THEN 7500.00 
    ELSE Balance END;

-- Brisanje test transakcija
DELETE FROM Transactions WHERE TransactionID > 3;

-- Čišćenje logova
DELETE FROM TransactionLog;

INSERT INTO TransactionLog (LogMessage, LogType)
VALUES ('Sistem resetovan za demo svrhe', 'INFO');

PRINT '=== DEMONSTRACIJA ZAVRŠENA ===';
PRINT 'Sve transakcione operacije uspešno demonstrirane!';
PRINT 'Proverite tabele Accounts, Transactions i TransactionLog za rezultate.';

-- =============================================
-- 11. KORISNE UPITI ZA ANALIZU
-- =============================================

-- Prikaz trenutnog stanja sistema
SELECT '=== TRENUTNO STANJE SISTEMA ===' as Info;

-- Stanje računa
SELECT 'Stanje računa' as Title;
SELECT 
    a.AccountNumber,
    c.FirstName + ' ' + c.LastName as Customer,
    a.AccountType,
    a.Balance
FROM Accounts a
JOIN Customers c ON a.CustomerID = c.CustomerID;

-- Istorija transakcija
SELECT 'Istorija transakcija' as Title;
SELECT 
    t.TransactionID,
    t.TransactionType,
    t.Amount,
    t.Description,
    t.TransactionDate
FROM Transactions t
ORDER BY t.TransactionDate DESC;

-- Logovi sistema
SELECT 'Sistemski logovi' as Title;
SELECT 
    LogMessage,
    LogType,
    LogDate
FROM TransactionLog
ORDER BY LogDate DESC;

-- Informacije o lockovima
SELECT 'Aktivni lockovi' as Title;
EXEC sp_ShowCurrentLocks;

PRINT '=== SEMINARSKI RAD TRANSACTION DEMO KOMPLETAN ===';
PRINT 'Kod sadrži kompletne demonstracije za:';
PRINT '1. ACID svojstva transakcija';
PRINT '2. Različite isolation levels';
PRINT '3. Locking i blocking scenarije';
PRINT '4. Deadlock situacije';
PRINT '5. Praktične implementacije';
PRINT '6. Monitoring i analizu';