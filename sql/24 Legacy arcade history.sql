-- Iteration 24: correct the original Pump Out arcade history.
-- Apply after 23: sqlite3 -bail DATABASE < FILE
-- A song or chart is active if its latest event on the branch is not DELETE.
-- See https://pumpout2020.anyhowstep.com/dist/main.js (inVersionNonOptional).
-- Preserve limited releases, notes and the existing chart IDs.
-- Evidence and deliberately retained exceptions: audit/arcade-history-24.md.

BEGIN IMMEDIATE;

-- Fiesta EX 1.50 introduced these songs in Basic Mode and UCS. Their three
-- Basic charts were selectable before the full Fiesta 2 release. Preserve
-- the second milestone with EXISTS, as used for other changes in access.
-- https://namu.wiki/w/펌프%20잇%20업%202011%20FIESTA%20EX#s-5.5
-- https://pumpout.anyhowstep.com/song/268
-- https://pumpout.anyhowstep.com/chart/1568
-- #1645 has a scroll speed note; only fill missing descriptions.
WITH basic(songId, firstChartId) AS (
    VALUES
        (264, 1543), -- Monolith
        (267, 1559), -- Switchback
        (268, 1568), -- Ladybug
        (269, 1575), -- Hardkore of the North
        (270, 1579), -- Rippin' It Up
        (271, 1587), -- Tribe Attacker
        (272, 1594), -- Virtual Emotion
        (275, 1610), -- Heel and Toe
        (276, 1618), -- Rainspark
        (279, 1635), -- Be Alive (Raaban Inc. Mix)
        (280, 1643)  -- Star Command
)
UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS'),
    internalDescription = coalesce(e.internalDescription, 'Released for normal play.')
FROM basic b JOIN chart c USING (songId)
JOIN chartVersion debut ON debut.chartId = c.chartId AND debut.versionId = 170
JOIN operation o ON o.operationId = debut.operationId
WHERE c.chartId BETWEEN b.firstChartId AND b.firstChartId + 2
  AND o.internalTitle = 'INSERT' AND debut.internalDescription = 'Basic mode only'
  AND (e.chartId, e.versionId, e.operationId) = (c.chartId, 14, debut.operationId);

UPDATE songVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS'),
    internalDescription = coalesce(e.internalDescription, 'Released for normal play.')
FROM songVersion debut JOIN operation o USING (operationId)
WHERE debut.songId IN (264, 267, 268, 269, 270, 271, 272, 275, 276, 279, 280)
  AND debut.versionId = 170 AND o.internalTitle = 'INSERT'
  AND debut.internalDescription = 'Basic Mode and UCS only'
  AND (e.songId, e.versionId, e.operationId) = (debut.songId, 14, debut.operationId);

-- The notes distinguish Andamiro's debut from the first modeled appearance.
-- Keep those notes, release dates and identifier changes (324/B56, 001/1059).
-- Only Pumptris stayed available across both appearances.
WITH milestones(songId, previousVersion, previousOp, versionId, newOp) AS (
    VALUES ( 61, 93, 'DELETE', 83, 'REVIVE'), -- Mix 3-3 → BANYA HIPHOP REMIX
           ( 91, 80, 'INSERT', 79, 'EXISTS'), -- Pumptris 8Bit: WorldMax → Special Zone + WorldMax
           (158, 82, 'DELETE', 78, 'REVIVE')  -- RAW bonus → Exceed2 Opening
)
UPDATE songVersion AS e
SET operationId = replacement.operationId
FROM milestones x JOIN songVersion prev USING (songId)
JOIN operation prior ON prior.operationId = prev.operationId AND prior.internalTitle = x.previousOp
JOIN operation replacement ON replacement.internalTitle = x.newOp
WHERE prev.versionId = x.previousVersion
  AND (e.songId, e.versionId) = (x.songId, x.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

-- Hypnosis: the 1st Hard continued into 2nd. In 3rd and Season Evolution
-- the music was part of BanYa Hard Mix, with no standalone Hypnosis.
-- Match song #16 and Double #104. Keep the actual return in The Collection.
-- https://namu.wiki/w/Hypnosis
-- https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-The_3rd_Dance_Floor-/수록곡
-- https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-Season_Evolution-/수록곡
UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
FROM chart c JOIN songVersion s USING (songId)
JOIN operation o ON o.operationId = s.operationId
WHERE (c.chartId, c.songId, s.versionId, o.internalTitle) = (106, 16, 97, 'DELETE')
  AND (e.chartId, e.versionId) = (c.chartId, s.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE');

-- These charts returned after a removal. Keep the full revision notes,
-- unlock conditions, ratings and UPDATED labels on their original dates.
WITH returns(chartId, songId, removedVersion, versionId, oldOp) AS (
    VALUES
        -- Vook: Rebirth Half-Double returned as Another Freestyle in Zero.
        -- https://en.namu.wiki/w/Vook#s-3.2
        ( 278,  40, 84,  82, 'INSERT'),
        -- BANYA HIPHOP REMIX: the existing Single and Double returned in
        -- Exceed 2. Only the new Crazy (#412) debuted there.
        ( 411,  61, 93,  83, 'INSERT'),
        ( 413,  61, 93,  83, 'INSERT'),
        -- Exceed2 Opening: keep PumBi access in Fiesta 1.10, distinct from
        -- the song's listing in Fiesta 1.01 and normal play in Fiesta EX 1.50.
        (4325, 158, 82, 164, 'INSERT'),
        ( 509,  77, 80,  78, 'UPDATE'), -- What Do You Really Want? (last jump)
        ( 684, 104, 80,  77, 'UPDATE'), -- Gun Rock (scroll gimmick)
        -- Reworked Crazy charts at the XX launch.
        -- https://namu.wiki/w/서울구경#s-7
        -- https://www.youtube.com/watch?v=HuEdJ2SwwDE
        (5577, 761, 87, 145, 'UPDATE'), -- An Interesting View
        (5579, 762, 80, 145, 'UPDATE')  -- With My Lover
)
UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
FROM returns x JOIN chart c ON (c.chartId, c.songId) = (x.chartId, x.songId)
JOIN chartVersion removed ON removed.chartId = x.chartId AND removed.versionId = x.removedVersion
JOIN operation prev ON prev.operationId = removed.operationId AND prev.internalTitle = 'DELETE'
JOIN operation o ON o.internalTitle = x.oldOp
WHERE (e.chartId, e.versionId, e.operationId) = (c.chartId, x.versionId, o.operationId);

-- You again my love, XX v2.01.0: the transition change describes the
-- Co-Op 2 pattern. Keep the chart UPDATE and its UPDATED label.
UPDATE chartVersion AS e
SET internalDescription = s.internalDescription
FROM songVersion s JOIN chart c USING (songId) JOIN operation o USING (operationId)
WHERE (s.songId, c.chartId, s.versionId, o.internalTitle) = (512, 6009, 153, 'UPDATE')
  AND (e.chartId, e.versionId, e.operationId) = (c.chartId, s.versionId, s.operationId)
  AND s.internalDescription = 'Minor transition pattern change in the middle to make it more logical'
  AND e.internalDescription = 'Minor pattern changes';

-- Remove the song event only once the chart carries the full note.
DELETE FROM songVersion AS s
WHERE (s.songId, s.versionId) = (512, 153)
  AND s.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'UPDATE')
  AND s.internalDescription = 'Minor transition pattern change in the middle to make it more logical'
  AND EXISTS (
      SELECT 1 FROM chartVersion e JOIN chart c USING (chartId)
      WHERE (c.songId, e.chartId, e.versionId, e.operationId) = (s.songId, 6009, s.versionId, s.operationId)
        AND e.internalDescription = s.internalDescription
  );

-- Retain dated DELETE markers for mission-only content. Every other
-- operation would activate the entry. Two Prime notes explicitly left
-- the patch open. Only Chapter 11 has a verified introduction patch.
-- https://namu.wiki/w/펌프%20잇%20업/미션#s-6.1.11
-- https://www.youtube.com/watch?v=WWyEuB-3hKc
UPDATE chartVersion AS e
SET versionId = CASE WHEN c.chartId = 3156 THEN 103 ELSE e.versionId END,
    internalDescription = CASE c.chartId
        WHEN 3156 THEN 'Prime v1.11: Quest Zone only, Chapter 11, Step 4 (D25).'
        WHEN 3258 THEN 'Prime: Quest Zone only, Chapter 1, Step 4 (D19). Documented by v1.01; first patch unconfirmed.'
    END
FROM chart c JOIN operation o ON o.internalTitle = 'DELETE'
WHERE (c.chartId, c.songId) IN ((3156, 7), (3258, 74))
  AND (e.chartId, e.versionId, e.operationId) = (c.chartId, 1, o.operationId)
  AND e.internalDescription = 'Available as a last stage in a mission. Will check exact patch later.';

COMMIT;
