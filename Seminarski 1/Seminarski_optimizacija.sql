-- =============================================
-- KREIRANJE BAZE PODATAKA ZA DEMONSTRACIJU
-- =============================================

CREATE DATABASE OptimizacijaDemonstracija;
GO

USE OptimizacijaDemonstracija;
GO

-- =============================================
-- KREIRANJE TABELA BEZ INDEKSA (HEAP TABELE)
-- =============================================

CREATE TABLE Kupci (
    KupacID INT IDENTITY(1,1) NOT NULL,
    Ime NVARCHAR(50) NOT NULL,
    Prezime NVARCHAR(50) NOT NULL,
    Email NVARCHAR(100) NOT NULL,
    Telefon NVARCHAR(20),
    Grad NVARCHAR(50) NOT NULL,
    Adresa NVARCHAR(200),
    GodinaRodjenja INT NOT NULL,
    DatumRegistracije DATETIME2 NOT NULL DEFAULT GETDATE(),
    Aktivan BIT NOT NULL DEFAULT 1
);

CREATE TABLE KategorijeProizvoda (
    KategorijaID INT IDENTITY(1,1) NOT NULL,
    Naziv NVARCHAR(100) NOT NULL,
    Opis NVARCHAR(500)
);

CREATE TABLE Proizvodi (
    ProizvodID INT IDENTITY(1,1) NOT NULL,
    Naziv NVARCHAR(200) NOT NULL,
    Opis NVARCHAR(1000),
    Cena DECIMAL(10,2) NOT NULL,
    KategorijaID INT NOT NULL,
    Aktivan BIT NOT NULL DEFAULT 1,
    DatumKreiranja DATETIME2 NOT NULL DEFAULT GETDATE()
);

CREATE TABLE Porudzbine (
    PorudzbinaID INT IDENTITY(1,1) NOT NULL,
    KupacID INT NOT NULL,
    ProizvodID INT NOT NULL,
    Kolicina INT NOT NULL,
    CenaPoKomadu DECIMAL(10,2) NOT NULL,
    DatumPorudzbine DATETIME2 NOT NULL,
    Status NVARCHAR(20) NOT NULL DEFAULT 'Naruceno'
);

-- =============================================
-- GENERISANJE TEST PODATAKA
-- =============================================

INSERT INTO KategorijeProizvoda (Naziv, Opis) VALUES
('Elektronika', 'Elektricni uredjaji i oprema'),
('Bela tehnika', 'Kuhinjski i kucni aparati'),
('Racunari', 'Desktop i laptop racunari'),
('Mobilni telefoni', 'Pametni telefoni i oprema'),
('Odeca', 'Muska, zenska i decija odeca'),
('Obuca', 'Sportska, formalna i casual obuca'),
('Knjige', 'Knjizevnost, nauka, edukacija'),
('Sport', 'Sportska oprema i rekviziti');

DECLARE @i INT = 1;
DECLARE @Gradovi TABLE (Grad NVARCHAR(50));
INSERT INTO @Gradovi VALUES 
('Beograd'), ('Novi Sad'), ('Nis'), ('Kragujevac'), ('Subotica'),
('Cacak'), ('Zrenjanin'), ('Pancevo'), ('Smederevo'), ('Valjevo');

WHILE @i <= 50000
BEGIN
    INSERT INTO Kupci (Ime, Prezime, Email, Telefon, Grad, Adresa, GodinaRodjenja, DatumRegistracije, Aktivan)
    VALUES (
        'Kupac' + CAST(@i AS NVARCHAR(10)),
        'Prezime' + CAST(@i AS NVARCHAR(10)),
        'kupac' + CAST(@i AS NVARCHAR(10)) + '@email.com',
        '06' + RIGHT('000000' + CAST(@i % 1000000 AS NVARCHAR(6)), 6),
        (SELECT Grad FROM @Gradovi ORDER BY NEWID() OFFSET 0 ROWS FETCH NEXT 1 ROWS ONLY),
        'Adresa ' + CAST(@i AS NVARCHAR(10)),
        1950 + (@i % 50),
        DATEADD(DAY, -(@i % 365), GETDATE()),
        CASE WHEN @i % 10 > 0 THEN 1 ELSE 0 END
    );
    SET @i = @i + 1;
END;

SET @i = 1;
WHILE @i <= 10000
BEGIN
    INSERT INTO Proizvodi (Naziv, Opis, Cena, KategorijaID, Aktivan, DatumKreiranja)
    VALUES (
        'Proizvod ' + CAST(@i AS NVARCHAR(10)),
        'Opis proizvoda ' + CAST(@i AS NVARCHAR(10)),
        100 + (@i % 900) + (RAND() * 500),
        (@i % 8) + 1,
        CASE WHEN @i % 20 > 0 THEN 1 ELSE 0 END,
        DATEADD(DAY, -(@i % 730), GETDATE())
    );
    SET @i = @i + 1;
END;

SET @i = 1;
WHILE @i <= 200000
BEGIN
    INSERT INTO Porudzbine (KupacID, ProizvodID, Kolicina, CenaPoKomadu, DatumPorudzbine, Status)
    VALUES (
        (@i % 50000) + 1,
        (@i % 10000) + 1,
        1 + (@i % 10),
        50 + (@i % 450) + (RAND() * 200),
        DATEADD(DAY, -(@i % 1095), GETDATE()),
        CASE (@i % 5)
            WHEN 0 THEN 'Naruceno'
            WHEN 1 THEN 'Potvrdjeno'
            WHEN 2 THEN 'Isporuceno'
            WHEN 3 THEN 'Otkazano'
            ELSE 'Refundirano'
        END
    );
    SET @i = @i + 1;
END;

-- =============================================
-- DEMONSTRACIJA PROBLEMA BEZ INDEKSA
-- =============================================

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

PRINT '=== TEST 1: SELECT BEZ INDEKSA (TABLE SCAN) ===';
SELECT * FROM Kupci WHERE Grad = 'Beograd';

PRINT '=== TEST 2: JOIN BEZ INDEKSA ===';
SELECT 
    k.Ime,
    k.Prezime,
    p.Naziv AS Proizvod,
    po.DatumPorudzbine,
    po.Kolicina * po.CenaPoKomadu AS Ukupno
FROM Kupci k
INNER JOIN Porudzbine po ON k.KupacID = po.KupacID
INNER JOIN Proizvodi p ON po.ProizvodID = p.ProizvodID
WHERE k.Grad = 'Beograd'
    AND po.DatumPorudzbine BETWEEN '2023-01-01' AND '2023-12-31'
    AND p.Cena > 500;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- =============================================
-- KREIRANJE KLJUC EVA I OSNOVNIH INDEKSA
-- =============================================

ALTER TABLE Kupci ADD CONSTRAINT PK_Kupci PRIMARY KEY CLUSTERED (KupacID);
ALTER TABLE KategorijeProizvoda ADD CONSTRAINT PK_Kategorije PRIMARY KEY CLUSTERED (KategorijaID);
ALTER TABLE Proizvodi ADD CONSTRAINT PK_Proizvodi PRIMARY KEY CLUSTERED (ProizvodID);
ALTER TABLE Porudzbine ADD CONSTRAINT PK_Porudzbine PRIMARY KEY CLUSTERED (PorudzbinaID);

ALTER TABLE Proizvodi ADD CONSTRAINT FK_Proizvodi_Kategorije 
FOREIGN KEY (KategorijaID) REFERENCES KategorijeProizvoda(KategorijaID);

ALTER TABLE Porudzbine ADD CONSTRAINT FK_Porudzbine_Kupci 
FOREIGN KEY (KupacID) REFERENCES Kupci(KupacID);

ALTER TABLE Porudzbine ADD CONSTRAINT FK_Porudzbine_Proizvodi 
FOREIGN KEY (ProizvodID) REFERENCES Proizvodi(ProizvodID);

-- =============================================
-- KREIRANJE NON-CLUSTERED INDEKSA
-- =============================================

PRINT 'Kreiranje non-clustered indeksa na Kupci.Grad...';
CREATE NONCLUSTERED INDEX IX_Kupci_Grad ON Kupci(Grad);

PRINT 'Kreiranje kompozitnog indeksa na Porudzbine...';
CREATE NONCLUSTERED INDEX IX_Porudzbine_DatumKupac 
ON Porudzbine(DatumPorudzbine, KupacID);

PRINT 'Kreiranje covering indeksa na Proizvodi...';
CREATE NONCLUSTERED INDEX IX_Proizvodi_CenaKategorija 
ON Proizvodi(Cena, KategorijaID) 
INCLUDE (Naziv, Aktivan);

PRINT 'Kreiranje unique indeksa na Kupci.Email...';
CREATE UNIQUE NONCLUSTERED INDEX UQ_Kupci_Email 
ON Kupci(Email);

-- =============================================
-- DEMONSTRACIJA POBOLJSANJA SA INDEKSIMA
-- =============================================

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

PRINT '=== TEST 3: SELECT SA INDEKSOM (INDEX SEEK) ===';
SELECT * FROM Kupci WHERE Grad = 'Beograd';

PRINT '=== TEST 4: JOIN SA INDEKSIMA ===';
SELECT 
    k.Ime,
    k.Prezime,
    p.Naziv AS Proizvod,
    po.DatumPorudzbine,
    po.Kolicina * po.CenaPoKomadu AS Ukupno
FROM Kupci k
INNER JOIN Porudzbine po ON k.KupacID = po.KupacID
INNER JOIN Proizvodi p ON po.ProizvodID = p.ProizvodID
WHERE k.Grad = 'Beograd'
    AND po.DatumPorudzbine BETWEEN '2023-01-01' AND '2023-12-31'
    AND p.Cena > 500;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- =============================================
-- NAPREDNI TIPOVI INDEKSA
-- =============================================

PRINT 'Kreiranje filtered indeksa...';
CREATE NONCLUSTERED INDEX IX_Kupci_AktivniBeograd 
ON Kupci(Grad, GodinaRodjenja)
WHERE Aktivan = 1 AND Grad = 'Beograd';

PRINT 'Kreiranje indeksa na izracunatoj koloni...';
ALTER TABLE Kupci ADD GodinaRegistracije AS YEAR(DatumRegistracije);
CREATE NONCLUSTERED INDEX IX_Kupci_GodinaRegistracije 
ON Kupci(GodinaRegistracije);

-- =============================================
-- DEMONSTRACIJA NAPREDNIH INDEKSA
-- =============================================

PRINT '=== TEST 5: FILTERED INDEX ===';
SELECT Ime, Prezime, GodinaRodjenja
FROM Kupci
WHERE Aktivan = 1 AND Grad = 'Beograd' AND GodinaRodjenja > 1980;

PRINT '=== TEST 6: IZRACUNATA KOLONA ===';
SELECT Ime, Prezime, GodinaRegistracije
FROM Kupci
WHERE GodinaRegistracije = 2023;

-- =============================================
-- COLUMNSTORE INDEKS ZA ANALITICKE UPITE
-- =============================================

PRINT 'Kreiranje columnstore indeksa za analiticke upite...';
CREATE NONCLUSTERED COLUMNSTORE INDEX CS_Porudzbine 
ON Porudzbine (PorudzbinaID, KupacID, ProizvodID, Kolicina, CenaPoKomadu, DatumPorudzbine);

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

PRINT '=== TEST 7: ANALITICKI UPIT SA COLUMNSTORE ===';
SELECT 
    k.Grad,
    p.Naziv AS Proizvod,
    YEAR(po.DatumPorudzbine) AS Godina,
    MONTH(po.DatumPorudzbine) AS Mesec,
    COUNT(*) AS BrojPorudzbina,
    SUM(po.Kolicina * po.CenaPoKomadu) AS UkupnaVrednost,
    AVG(po.Kolicina * po.CenaPoKomadu) AS ProsecnaVrednost
FROM Kupci k
INNER JOIN Porudzbine po ON k.KupacID = po.KupacID
INNER JOIN Proizvodi p ON po.ProizvodID = p.ProizvodID
WHERE po.DatumPorudzbine BETWEEN '2022-01-01' AND '2023-12-31'
    AND p.Aktivan = 1
    AND k.Aktivan = 1
GROUP BY k.Grad, p.Naziv, YEAR(po.DatumPorudzbine), MONTH(po.DatumPorudzbine)
ORDER BY UkupnaVrednost DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- =============================================
-- UPOREDNA ANALIZA PERFORMANSI
-- =============================================

PRINT '=== UPOREDNA ANALIZA PERFORMANSI ===';

CREATE TABLE #RezultatiTestova (
    TestID INT IDENTITY PRIMARY KEY,
    NazivTesta NVARCHAR(100),
    VremeIzvrsavanjaMs INT,
    LogickaCitanja INT,
    FizickaCitanja INT,
    TipIndeksa NVARCHAR(50)
);

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
DECLARE @StartTime DATETIME2 = GETDATE();

SELECT COUNT(*) 
FROM Kupci k
INNER JOIN Porudzbine po ON k.KupacID = po.KupacID
WHERE k.Grad = 'Beograd';

INSERT INTO #RezultatiTestova (NazivTesta, VremeIzvrsavanjaMs, LogickaCitanja, FizickaCitanja, TipIndeksa)
VALUES ('Bez indeksa', 
        DATEDIFF(MILLISECOND, @StartTime, GETDATE()),
        0, 0, 'HEAP');

SET @StartTime = GETDATE();

SELECT COUNT(*) 
FROM Kupci k WITH(INDEX(IX_Kupci_Grad))
INNER JOIN Porudzbine po WITH(INDEX(IX_Porudzbine_DatumKupac)) ON k.KupacID = po.KupacID
WHERE k.Grad = 'Beograd';

INSERT INTO #RezultatiTestova (NazivTesta, VremeIzvrsavanjaMs, LogickaCitanja, FizickaCitanja, TipIndeksa)
VALUES ('Non-clustered indeksi', 
        DATEDIFF(MILLISECOND, @StartTime, GETDATE()),
        0, 0, 'Non-clustered');

SET @StartTime = GETDATE();

SELECT COUNT(*) 
FROM Kupci k
INNER JOIN Porudzbine po WITH(INDEX(CS_Porudzbine)) ON k.KupacID = po.KupacID
WHERE k.Grad = 'Beograd';

INSERT INTO #RezultatiTestova (NazivTesta, VremeIzvrsavanjaMs, LogickaCitanja, FizickaCitanja, TipIndeksa)
VALUES ('Columnstore indeks', 
        DATEDIFF(MILLISECOND, @StartTime, GETDATE()),
        0, 0, 'Columnstore');

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

SELECT 
    NazivTesta,
    VremeIzvrsavanjaMs,
    LogickaCitanja,
    TipIndeksa,
    CAST(VremeIzvrsavanjaMs * 100.0 / (SELECT MAX(VremeIzvrsavanjaMs) FROM #RezultatiTestova) AS DECIMAL(5,2)) AS UcinakProcenat
FROM #RezultatiTestova
ORDER BY VremeIzvrsavanjaMs;

-- =============================================
-- ANALIZA INDEKSA I FRAGMENTACIJE
-- =============================================

PRINT '=== ANALIZA INDEKSA ===';
SELECT 
    OBJECT_NAME(i.object_id) AS Tabela,
    i.name AS Indeks,
    i.type_desc AS Tip,
    ps.avg_fragmentation_in_percent AS Fragmentacija,
    ps.page_count AS BrojStranica,
    ps.record_count AS BrojZapisa,
    CASE 
        WHEN ps.avg_fragmentation_in_percent > 30 THEN 'REBUILD POTREBAN'
        WHEN ps.avg_fragmentation_in_percent > 10 THEN 'REORGANIZE POTREBAN'
        ELSE 'OK'
    END AS Preporuka
FROM sys.indexes i
INNER JOIN sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'DETAILED') ps
    ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE i.name IS NOT NULL
ORDER BY ps.avg_fragmentation_in_percent DESC;

-- =============================================
-- ODRZAVANJE INDEKSA
-- =============================================

PRINT '=== ODRZAVANJE INDEKSA ===';

PRINT 'Reorganizacija indeksa...';
ALTER INDEX IX_Kupci_Grad ON Kupci REORGANIZE;
ALTER INDEX IX_Porudzbine_DatumKupac ON Porudzbine REORGANIZE;

PRINT 'Rebuild indeksa...';
ALTER INDEX IX_Proizvodi_CenaKategorija ON Proizvodi REBUILD;

PRINT 'Azuriranje statistike...';
UPDATE STATISTICS Kupci WITH FULLSCAN;
UPDATE STATISTICS Porudzbine WITH FULLSCAN;
UPDATE STATISTICS Proizvodi WITH FULLSCAN;

-- =============================================
-- DEMONSTRACIJA EXECUTION PLANOVA
-- =============================================

PRINT '=== ANALIZA EXECUTION PLANOVA ===';

SET SHOWPLAN_TEXT ON;
GO

SELECT 
    k.Ime,
    k.Prezime,
    p.Naziv,
    SUM(po.Kolicina * po.CenaPoKomadu) AS Ukupno
FROM Kupci k
INNER JOIN Porudzbine po ON k.KupacID = po.KupacID
INNER JOIN Proizvodi p ON po.ProizvodID = p.ProizvodID
WHERE k.Grad = 'Beograd'
    AND po.DatumPorudzbine >= '2023-01-01'
GROUP BY k.Ime, k.Prezime, p.Naziv
HAVING SUM(po.Kolicina * po.CenaPoKomadu) > 1000;

GO
SET SHOWPLAN_TEXT OFF;

-- =============================================
-- QUERY STORE ZA PRACENJE PERFORMANSI
-- =============================================

ALTER DATABASE OptimizacijaDemonstracija SET QUERY_STORE = ON;

ALTER DATABASE OptimizacijaDemonstracija SET QUERY_STORE (
    OPERATION_MODE = READ_WRITE,
    CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = 30),
    DATA_FLUSH_INTERVAL_SECONDS = 900,
    MAX_STORAGE_SIZE_MB = 100,
    INTERVAL_LENGTH_MINUTES = 10
);

-- =============================================
-- ZAKLJUČNA ANALIZA I PREPORUKE
-- =============================================

PRINT '=== ZAKLJUČNA ANALIZA ===';

SELECT 
    OBJECT_NAME(ius.object_id) AS Tabela,
    i.name AS Indeks,
    i.type_desc AS Tip,
    ius.user_seeks AS Seekovi,
    ius.user_scans AS Scanovi,
    ius.user_lookups AS Lookupovi,
    ius.user_updates AS Azuriranja,
    CASE 
        WHEN ius.user_seeks + ius.user_scans + ius.user_lookups = 0 THEN 0
        ELSE ius.user_updates * 100.0 / (ius.user_seeks + ius.user_scans + ius.user_lookups)
    END AS OdnosAzuriranjaCitanja
FROM sys.dm_db_index_usage_stats ius
INNER JOIN sys.indexes i ON ius.object_id = i.object_id AND ius.index_id = i.index_id
WHERE ius.database_id = DB_ID()
    AND i.name IS NOT NULL
ORDER BY ius.user_seeks + ius.user_scans DESC;

PRINT '=== PREPORUKE ZA OPTIMIZACIJU ===';
PRINT '1. Clustered indeksi - osnovni PK constrainte';
PRINT '2. Non-clustered indeksi - za cesto koriscene kolone';
PRINT '3. Covering indeksi - ukljucene dodatne kolone';
PRINT '4. Filtered indeksi - za specificne subsetove podataka';
PRINT '5. Columnstore indeksi - za analiticke upite';
PRINT '6. Redovno odrzavanje - reorganizacija i rebuild';
PRINT '7. Monitoring - pracenje upotrebe indeksa';

PRINT '=== DEMONSTRACIJA ZAVRSENA ===';
PRINT 'Baza podataka i svi indeksi su uspesno kreirani.';