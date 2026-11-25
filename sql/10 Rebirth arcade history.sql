-- Iteration 10: restore the Korean arcade Rebirth catalog after 00-09.
-- Release table: https://yuuto.kr/w/펌프_잇_업_THE_REBIRTH/수록곡
-- Rebirth step archive: https://web.archive.org/web/20060716061036id_/http://stageclear.net/data_rebirth.htm
-- Full Double and Division menus: https://youtu.be/i5uyVRxDvBw?t=379 and https://youtu.be/i5uyVRxDvBw?t=420
-- Corrected Hard ratings: https://youtu.be/i5uyVRxDvBw?t=142 and https://youtu.be/i5uyVRxDvBw?t=144
-- Street Show Down Half Double: https://youtu.be/i5uyVRxDvBw?t=280
-- Set Me Up and The Waves Full Double: https://youtu.be/i5uyVRxDvBw?t=365 and https://youtu.be/i5uyVRxDvBw?t=369
-- Mix appearances: https://web.archive.org/web/20200220213312id_/http://www.ph-online.net/html/ph_mixapplist.html
-- Apply once after 09: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _rebirth_version AS
WITH releases(key, mixTitle) AS (
    VALUES
        ('Rebirth',    'The Rebirth'),
        ('Premiere 2', 'The Premiere 2')
)
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _rebirth_song AS
SELECT songId, gameIdentifier AS code
FROM songGameIdentifier
WHERE length(gameIdentifier) = 3 AND gameIdentifier BETWEEN '701' AND '736';

-- These Half Double charts and all 23 Division charts already exist in Premiere 2.
-- Move their initial events back one release without creating new chart IDs.
CREATE TEMP TABLE _rebirth_earlier AS
WITH halfDouble(code, level) AS (
    VALUES
        ('701', '08'),
        ('702', '02'),
        ('704', '06'),
        ('706', '05'),
        ('707', '02'),
        ('708', '04'),
        ('711', '09'),
        ('712', '10'),
        ('713', '05'),
        ('714', '07'),
        ('716', '03'),
        ('717', '06'),
        ('718', '05'),
        ('736', '07')
)
SELECT c.chartId
FROM _rebirth_song s JOIN chart c USING (songId)
JOIN chartVersion cv USING (chartId)
JOIN _rebirth_version v ON v.key = 'Premiere 2' AND v.versionId = cv.versionId
JOIN operation o ON o.operationId = cv.operationId AND o.internalTitle = 'INSERT'
JOIN chartRatingVersion rv ON rv.chartId = c.chartId AND rv.versionId = v.versionId
JOIN chartRating r USING (chartRatingId, chartId)
JOIN mode m USING (modeId) JOIN difficulty d USING (difficultyId)
LEFT JOIN halfDouble h ON h.code = s.code AND h.level = d.internalTitle
WHERE (m.internalTitle = 'Half-Double' AND h.code IS NOT NULL)
   OR (m.internalTitle = 'Single' AND d.internalTitle = '??'
       AND cv.internalDescription = 'Available in Division mode.');

UPDATE chartVersion
SET versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
WHERE versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Premiere 2')
  AND chartId IN (SELECT chartId FROM _rebirth_earlier);

UPDATE chartRatingVersion
SET versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
WHERE versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Premiere 2')
  AND chartId IN (SELECT chartId FROM _rebirth_earlier);

-- Rebirth already uses the same menu labels as Premiere 2, not NORMAL/FREESTYLE.
-- Replace the obsolete Rebirth bindings before moving the Premiere 2 removals.
DELETE FROM chartLabelVersion
WHERE versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
  AND chartLabelId IN (
      SELECT cl.chartLabelId
      FROM _rebirth_song s JOIN chart c USING (songId)
      JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
      JOIN chartLabelVersion lv USING (chartLabelId)
      JOIN _rebirth_version v ON v.key = 'Premiere 2' AND v.versionId = lv.versionId
      JOIN operation o ON o.operationId = lv.operationId AND o.internalTitle = 'DELETE'
      WHERE l.internalTitle IN ('NORMAL', 'FREESTYLE')
  );

UPDATE chartLabelVersion
SET versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
WHERE versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Premiere 2')
  AND chartLabelId IN (
      SELECT cl.chartLabelId
      FROM _rebirth_song s JOIN chart c USING (songId)
      JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
      WHERE l.internalTitle IN ('EASY', 'NORMAL', 'FULL DOUBLE', 'FREESTYLE')
         OR (l.internalTitle = 'HALF-DOUBLE' AND c.chartId IN (SELECT chartId FROM _rebirth_earlier))
  );

-- These ratings differ in the Korean menu. Pin the original
-- ratings in Premiere 2 before replacing their Rebirth bindings.
CREATE TEMP TABLE _rebirth_rating_fix AS
WITH fixes(code, labelTitle, modeTitle, oldLevel, newLevel) AS (
    VALUES
        ('701', 'HARD',        'Single',      '05', '06'),
        ('701', 'FULL DOUBLE', 'Double',      '07', '08'),
        ('707', 'HARD',        'Single',      '04', '05'),
        ('709', 'HALF-DOUBLE', 'Half-Double', '04', '05'),
        ('717', 'FULL DOUBLE', 'Double',      '06', '07'),
        ('733', 'FULL DOUBLE', 'Double',      '03', '04'),
        ('734', 'FULL DOUBLE', 'Double',      '04', '03')
)
SELECT c.chartId, r.modeId, r.chartRatingId AS oldRatingId, target.difficultyId
FROM fixes f JOIN _rebirth_song s USING (code) JOIN chart c USING (songId)
JOIN chartRatingVersion rv USING (chartId)
JOIN _rebirth_version v ON v.key = 'Rebirth' AND v.versionId = rv.versionId
JOIN chartRating r USING (chartRatingId, chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = f.modeTitle
JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.labelTitle
JOIN difficulty old ON old.difficultyId = r.difficultyId AND old.internalTitle = f.oldLevel
JOIN difficulty target ON target.internalTitle = f.newLevel;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY f.chartId),
       f.chartId, f.modeId, f.difficultyId
FROM _rebirth_rating_fix f
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r
    WHERE r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = f.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT f.oldRatingId, f.chartId, v.versionId
FROM _rebirth_rating_fix f JOIN _rebirth_version v ON v.key = 'Premiere 2'
WHERE NOT EXISTS (
    SELECT 1 FROM chartRatingVersion rv WHERE rv.chartId = f.chartId AND rv.versionId = v.versionId
);

UPDATE chartRatingVersion AS rv
SET chartRatingId = (
    SELECT r.chartRatingId
    FROM _rebirth_rating_fix f JOIN chartRating r USING (chartId, modeId, difficultyId)
    WHERE f.chartId = rv.chartId
)
WHERE rv.versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
  AND rv.chartId IN (SELECT chartId FROM _rebirth_rating_fix);

-- Leave one Vook Half Double in Rebirth. The other chart remains in Infinity.
UPDATE chartVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
WHERE versionId = (SELECT versionId FROM _rebirth_version WHERE key = 'Rebirth')
  AND chartId IN (
      SELECT c.chartId
      FROM _rebirth_song s JOIN chart c USING (songId)
      JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
      WHERE s.code = '735' AND l.internalTitle = 'PREMIERE 2'
  );

-- Tell Me was absent from Rebirth but returned in Premiere 2.
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT g.songId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g CROSS JOIN _rebirth_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Rebirth' THEN 'DELETE' ELSE 'REVIVE' END
WHERE g.gameIdentifier = '320';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT DISTINCT c.chartId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartLabel cl USING (chartId) JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'HARD'
JOIN chartRating r USING (chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '04'
CROSS JOIN _rebirth_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Rebirth' THEN 'DELETE' ELSE 'REVIVE' END
WHERE g.gameIdentifier = '320';

DROP TABLE _rebirth_rating_fix;
DROP TABLE _rebirth_earlier;
DROP TABLE _rebirth_song;
DROP TABLE _rebirth_version;

COMMIT;
