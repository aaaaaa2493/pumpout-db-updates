-- Iteration 23: repair availability transitions introduced by the arcade backfills.
-- Apply after 22: sqlite3 -bail DATABASE < FILE
-- Use the same chart IDs as the backfills. Limit edits to the arcade branch.

BEGIN IMMEDIATE;

CREATE TEMP VIEW _history23_release AS
SELECT v.versionId, m.internalTitle AS mixTitle
FROM version v JOIN mix m USING (mixId)
WHERE v.internalTitle = 'default';

-- 22 moved BanYa Hard Mix's arcade events from #10685 to #5182.
CREATE TEMP TABLE _history23_requires_22 (chartId INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _history23_requires_22
VALUES ((
    SELECT c.chartId
    FROM chart c JOIN chartVersion e USING (chartId)
    JOIN _history23_release v USING (versionId) JOIN operation o USING (operationId)
    WHERE (c.chartId, c.songId) = (5182, 706)
      AND v.mixTitle = '3rd O.B.G' AND o.internalTitle = 'INSERT'
));
DROP TABLE _history23_requires_22;

-- 16 removed the Season Evolution gap for Extravaganza and Another Truth.
-- Both songs now carry straight through The Collection.
-- https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-Season_Evolution-/수록곡
-- https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
DELETE FROM songVersion
WHERE songId IN (13, 24)
  AND versionId = (SELECT versionId FROM _history23_release WHERE mixTitle = 'The Collection')
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
  AND internalDescription IS NULL;

WITH redundant(chartId, songId, mixTitle, operationTitle) AS (
    VALUES
        -- Collection used the 2nd Hard (#10223) alongside the O.B.G. Crazy.
        -- Perfect offered both Hard charts. #91 left in Extra and returned in Zero.
        -- The Premiere table on Yuuto repeats Perfect's two Hard slots, but
        -- the Zero comparison describes only 2nd Hard in Premiere. Keep #10223.
        -- https://en.namu.wiki/w/펌프%20잇%20업%20The%20Collection#s-3
        -- https://yuuto.kr/w/펌프_잇_업_Perfect_Collection/수록곡
        -- https://youtu.be/qxnn5LNUgnw
        (  91,  13, 'The Rebirth',                 'DELETE'),
        (  92,  13, 'The Collection',              'REVIVE'),

        -- Another Truth: 2nd has its own Double (#10693). #154 starts in 3rd.
        -- SE and Collection have N3/H5/D5. Retain 16's working assignment of
        -- the 1st Singles to SE; the menus alone cannot date the pattern swap.
        -- https://web.archive.org/web/20041224150159id_/http://www.stageclear.net:80/step/2nd/Double/truth.gif
        -- https://web.archive.org/web/20041224131805id_/http://www.stageclear.net:80/step/3rd/Easy/truth.gif
        -- https://d.namu.moe/w/또다른%20진심
        ( 154,  24, '2nd Ultimate Remix',          'DELETE'),
        ( 154,  24, 'The O.B.G / Season Evolution', 'REVIVE'),
        ( 154,  24, 'The Collection',              'REVIVE'),
        ( 158,  24, 'The Collection',              'REVIVE'),
        ( 159,  24, 'The Collection',              'REVIVE'),

        -- Don't Bother Me: 3rd has Easy and Double only. Hard starts in Extra.
        -- https://web.archive.org/web/20080412070401id_/http://www.stageclear.net:80/data_3rd.htm
        -- https://web.archive.org/web/20041224113731id_/http://www.stageclear.net/step/Extra/Hard/caution.gif
        (3129,  19, 'The O.B.G / Season Evolution', 'DELETE'),
        (3129,  19, 'The Collection',              'DELETE'),
        (3129,  19, 'The Perfect Collection',      'DELETE'),
        -- PREX and PREX 2 list N1/D4 with empty Hard and Crazy columns.
        -- Prefer those release-specific rows over the returns in 12 and 09.
        -- PREX 3 explicitly lists both H5 (#3129) and C5 (#125).
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREX/수록곡
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREX_2/수록곡
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREX_3/수록곡
        (3129,  19, 'The Prex',                    'REVIVE'),
        (3129,  19, 'The Rebirth',                 'DELETE'),
        (3129,  19, 'The Premiere 2',              'DELETE'),
        (3129,  19, 'The Prex 2',                  'REVIVE'),
        (3129,  19, 'The Premiere 3',              'DELETE'),

        -- BanYa Hard Mix (Mix 7): the Remix Crazy command 51535153 still
        -- worked from SE through Perfect (O.B.G. §2.2, note 2). Infer
        -- continuity as for Mix 6; SE and Collection list the slot as unknown.
        -- https://dark.namu.moe/w/펌프%20잇%20업%20The%20O.B.G.%20-The%203rd%20Dance%20Floor-
        -- https://ko.wikipedia.org/w/index.php?oldid=39268934
        -- https://ko.wikipedia.org/w/index.php?oldid=39268937
        -- https://ko.wikipedia.org/w/index.php?oldid=39268938
        (5182, 706, 'The O.B.G / Season Evolution', 'DELETE'),
        (5182, 706, 'The Perfect Collection',      'INSERT'),
        (5182, 706, 'The Perfect Collection',      'REVIVE'), -- earlier copy of 23

        -- PREX 2 removed the entire Half-Double mode. Premiere 3 restored
        -- the mode, but these ten tracks were out of the song list by then.
        -- Keep the PREX 2 removals from 08 and Top City's later Double history.
        -- https://web.archive.org/web/20060716061036id_/http://stageclear.net/data_rebirth.htm
        -- https://web.archive.org/web/20200123070009id_/http://www.ph-online.net/html/ph_songlist1.html
        -- https://yuuto.kr/w/펌프_잇_업_THE_REBIRTH/수록곡
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREMIERE_2/수록곡
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREX_2
        -- https://yuuto.kr/w/펌프_잇_업_THE_PREX_2/수록곡
        -- Mission Possible (706) is absent from the 56-track Premiere 3 lists
        -- in LNAXO and Korean Wikipedia, despite its inclusion on Yuuto.
        -- https://web.archive.org/web/20190605071846id_/https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
        -- https://ko.wikipedia.org/wiki/펌프_잇_업_프리미어_3
        -- https://web.archive.org/web/20200220213312id_/http://www.ph-online.net/html/ph_mixapplist.html
        (2523, 438, 'The Premiere 3',              'DELETE'), -- Top City
        (3194,  39, 'The Premiere 3',              'DELETE'), -- Dance with me
        (3199,  29, 'The Premiere 3',              'DELETE'), -- Emperor
        (3204, 435, 'The Premiere 3',              'DELETE'), -- Miss S' story
        (3212,  33, 'The Premiere 3',              'DELETE'), -- Point Break
        (3215,  38, 'The Premiere 3',              'DELETE'), -- Set me up
        (3219,  36, 'The Premiere 3',              'DELETE'), -- Till the end of time
        (6553, 436, 'The Premiere 3',              'DELETE'), -- Mission Possible
        (6557, 439, 'The Premiere 3',              'DELETE'), -- We will meet again
        (6560, 437, 'The Premiere 3',              'DELETE'), -- Street show down: keep LNAXO's HD5 in Rebirth, HD4 in Premiere 2

        -- Only one Vook HD9 in Rebirth/Premiere 2: #278, later Another Freestyle.
        -- Infinity offers both D12 (#278) and H9 (#3222, "Premiere 2") with
        -- the same 354 note rows. Keep both IDs and their PRO-family history.
        -- https://en.namu.wiki/w/Vook#s-3.2
        -- https://archive.org/details/pump-it-up-infinity (REBIRTH - PREX 3/Vook/Vook.ssc)
        -- https://archive.org/details/pump-it-up-pro-2-ac_202411 (Crosover/Vook/Vook.sm)
        (3222,  40, 'The Rebirth',                 'DELETE'),
        (3222,  40, 'The Premiere 2',              'DELETE'),
        (3222,  40, 'The Prex 2',                  'DELETE'),
        (3222,  40, 'The Premiere 3',              'DELETE'),
        (3222,  40, 'The Prex 3',                  'DELETE'),
        (3222,  40, 'Exceed',                      'DELETE')
)
DELETE FROM chartVersion
WHERE internalDescription IS NULL
  AND (chartId, versionId, operationId) IN (
      SELECT c.chartId, v.versionId, o.operationId
      FROM redundant r JOIN chart c USING (chartId, songId)
      JOIN _history23_release v USING (mixTitle)
      JOIN operation o ON o.internalTitle = r.operationTitle
  );

WITH corrections(chartId, songId, mixTitle, oldOp, newOp) AS (
    VALUES
        -- First appearances after removing the leading DELETEs.
        (  154,   24, '3rd O.B.G',              'REVIVE', 'INSERT'),
        ( 3129,   19, 'Extra',                  'REVIVE', 'INSERT'),
        -- Slam: Perfect Crazy 9 → Extra Expert Single 4th → Premiere Crazy 9.
        -- Keep the mode note for Extra. The exclusive Expert Double is #10652.
        -- https://web.archive.org/web/20060716060903id_/http://stageclear.net/data_pc.htm
        -- https://web.archive.org/web/20060703044012id_/http://stageclear.net/data_extra.htm
        -- https://web.archive.org/web/20060505231153id_/http://www.ph-online.net/html/ph_songlist1.html
        (  111,   17, 'Extra',                  'INSERT', 'EXISTS'),
        -- 17–18 added earlier runs of Another Truth and Fever.
        (10670,   24, 'The Perfect Collection', 'INSERT', 'REVIVE'),
        -- Fever (214): 2nd Easy 3, absent in 3rd/SE, Collection Normal 3.
        -- Keep 18's working match. The identity of Extra #10407 is unverified.
        -- https://yuuto.kr/w/펌프_잇_업_The_2nd_Dance_Floor/수록곡
        -- https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
        (10674, 1275, 'The Collection',         'INSERT', 'REVIVE')
)
UPDATE chartVersion AS e
SET operationId = replacement.operationId
FROM corrections x JOIN chart c USING (chartId, songId)
JOIN _history23_release v USING (mixTitle)
JOIN operation original ON original.internalTitle = x.oldOp
JOIN operation replacement ON replacement.internalTitle = x.newOp
WHERE (e.chartId, e.versionId, e.operationId) = (c.chartId, v.versionId, original.operationId);

-- The Collection: only the 2nd Hard was selectable. O.B.G. Crazy was
-- still level 8; Perfect Collection marks the decrease to 5 in blue.
-- https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
-- https://yuuto.kr/w/펌프_잇_업_Perfect_Collection/수록곡
DELETE FROM chartRatingVersion
WHERE (chartId, chartRatingId) = (91, 41354)
  AND versionId = (SELECT versionId FROM _history23_release WHERE mixTitle = 'The Collection');

DELETE FROM chartRating
WHERE (chartId, chartRatingId) = (91, 41354)
  AND NOT EXISTS (SELECT 1 FROM chartRatingVersion WHERE chartRatingId = 41354);

WITH moves(chartId, mode, level, oldMix, newMix) AS (
    VALUES (  92, 'S', 5, 'The Collection', 'The Perfect Collection'),
           (3129, 'S', 5, '3rd O.B.G',      'Extra')  -- Don't Bother Me Hard
)
UPDATE chartRatingVersion AS e
SET versionId = target.versionId
FROM moves x JOIN chartRating r USING (chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalAbbreviation = x.mode
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.value = x.level
JOIN _history23_release source ON source.mixTitle = x.oldMix
JOIN _history23_release target ON target.mixTitle = x.newMix
WHERE (e.chartId, e.chartRatingId, e.versionId) = (x.chartId, r.chartRatingId, source.versionId);

-- Another Truth: 19 kept an inactive D7 in 2nd. The playable Double
-- there is #10693 D5. Keep #154's D7 from Perfect Collection onwards.
-- Vook: H9 is shared with Infinity and Half-Double with PRO R5.
DELETE FROM chartRatingVersion
WHERE (chartId, chartRatingId, versionId) IN (
    SELECT 154, 44753, versionId FROM _history23_release WHERE mixTitle = '2nd Ultimate Remix'
    UNION ALL
    SELECT 3222, 48146, versionId FROM _history23_release WHERE mixTitle = 'The Rebirth'
);

-- Keep Vook's Half-Double and BanYa Hard Mix's Crazy labels in step with availability.
WITH obsolete(chartId, labelTitle, mixTitle, operationTitle) AS (
    VALUES
        (3222, 'HALF-DOUBLE', 'The Rebirth',                  'INSERT'),
        (3222, 'HALF-DOUBLE', 'Exceed',                       'DELETE'),
        (5182, 'CRAZY',       'The O.B.G / Season Evolution', 'DELETE'),
        (5182, 'CRAZY',       'The Perfect Collection',       'INSERT')
)
DELETE FROM chartLabelVersion
WHERE internalDescription IS NULL
  AND (chartLabelId, versionId, operationId) IN (
      SELECT cl.chartLabelId, v.versionId, o.operationId
      FROM obsolete x JOIN chartLabel cl USING (chartId)
      JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = x.labelTitle
      JOIN _history23_release v USING (mixTitle)
      JOIN operation o ON o.internalTitle = x.operationTitle
  );

WITH moves(chartId, labelTitle, operationTitle, oldMix, newMix) AS (
    -- The 3rd Easy slot belongs to #10692. #158 returns as Normal in SE.
    VALUES ( 158, 'NORMAL', 'INSERT', '3rd O.B.G', 'The O.B.G / Season Evolution'),
           (3129, 'HARD',   'INSERT', '3rd O.B.G', 'Extra')
    UNION ALL
        -- Seven Half-Double labels still ended with the song in Premiere 3.
    -- Top City's later label change belongs to its conversion to Double.
    SELECT chartId, 'HALF-DOUBLE', 'DELETE', 'The Premiere 3', 'The Prex 2'
    FROM chart WHERE chartId IN (3204, 3212, 3215, 3219, 6553, 6557, 6560)
)
UPDATE chartLabelVersion AS e
SET versionId = target.versionId
FROM moves x JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = x.labelTitle
JOIN operation o ON o.internalTitle = x.operationTitle
JOIN _history23_release source ON source.mixTitle = x.oldMix
JOIN _history23_release target ON target.mixTitle = x.newMix
WHERE (e.chartLabelId, e.versionId, e.operationId) = (cl.chartLabelId, source.versionId, o.operationId);

DROP VIEW _history23_release;
COMMIT;
