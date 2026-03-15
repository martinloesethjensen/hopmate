#!/usr/bin/env fish
# End-to-end smoke test for the HopMate API.
# Usage: fish scripts/test_api.fish [base_url]
# Requires: curl, jq

if test (count $argv) -gt 0
    set BASE_URL $argv[1]
else
    set BASE_URL "http://localhost:8080"
end

set BEER_ID "5c280d3f-b137-40f7-b8b5-6b3a9f5e213b"
set PASS 0
set FAIL 0

function check
    set -l name $argv[1]
    set -l got $argv[2]
    set -l expected $argv[3]
    if test "$got" = "$expected"
        echo "  ✓ $name"
        set -g PASS (math $PASS + 1)
    else
        echo "  ✗ $name (got: $got, expected: $expected)"
        set -g FAIL (math $FAIL + 1)
    end
end

# Write response body to a temp file; return body on stdout, HTTP code on second line.
# Avoids using the reserved fish variable 'status'.
function curl_json
    set -l tmp (mktemp)
    set -l http_code (curl -s -o $tmp -w "%{http_code}" $argv)
    set -l body (cat $tmp)
    rm -f $tmp
    echo $body
    echo $http_code
end

function curl_code
    curl -s -o /dev/null -w "%{http_code}" $argv
end

echo ""
echo "=== HopMate API smoke test ==="
echo "    $BASE_URL"
echo ""

# ── Health & Usage ─────────────────────────────────────────────────────────────
echo "── Health & Usage ──"

echo "1. GET /health"
set -l r1 (curl_json "$BASE_URL/health")
check "status 200" $r1[2] "200"
check "body is ok" $r1[1] "ok"

echo ""
echo "2. GET /usage"
check "status 200" (curl_code "$BASE_URL/usage") "200"

echo ""
echo "3. POST /usage (expect 405)"
check "status 405" (curl_code -X POST "$BASE_URL/usage") "405"

# ── Beer catalog ───────────────────────────────────────────────────────────────
echo ""
echo "── Beer catalog ──"

echo "4. GET /beers/search?q=punk"
set -l r4 (curl_json "$BASE_URL/beers/search?q=punk")
check "status 200" $r4[2] "200"
if test "$r4[2]" = "200"
    set -l cnt (echo $r4[1] | jq 'length')
    check "returns results" (test $cnt -gt 0; and echo ok; or echo empty) "ok"
    echo "    results: $cnt beers"
else
    echo "    error: $r4[1]"
end

echo ""
echo "5. GET /beers/search?q=ipa&count=5"
set -l r5 (curl_json "$BASE_URL/beers/search?q=ipa&count=5")
check "status 200" $r5[2] "200"
if test "$r5[2]" = "200"
    set -l cnt (echo $r5[1] | jq 'length')
    check "at most 5 results" (test $cnt -le 5; and echo ok; or echo too_many) "ok"
    echo "    results: $cnt beers"
end

echo ""
echo "6. GET /beers/search (no q — expect 400)"
check "status 400" (curl_code "$BASE_URL/beers/search") "400"

echo ""
echo "7. POST /beers/search (expect 405)"
check "status 405" (curl_code -X POST "$BASE_URL/beers/search?q=punk") "405"

echo ""
echo "8. GET /beers/$BEER_ID"
set -l r8 (curl_json "$BASE_URL/beers/$BEER_ID")
check "status 200" $r8[2] "200"
if test "$r8[2]" = "200"
    set -l beer_name (echo $r8[1] | jq -r '.name')
    set BREWER_ID (echo $r8[1] | jq -r '.brewerId')
    check "name present" (test -n "$beer_name" -a "$beer_name" != "null"; and echo ok; or echo missing) "ok"
    check "brewerId present" (test -n "$BREWER_ID" -a "$BREWER_ID" != "null"; and echo ok; or echo missing) "ok"
    echo "    name=$beer_name  brewerId=$BREWER_ID"
else
    echo "    error: $r8[1]"
end

echo ""
echo "9. GET /beers/unknown-id (expect 404)"
check "status 404" (curl_code "$BASE_URL/beers/unknown-id") "404"

# ── Brewer catalog ─────────────────────────────────────────────────────────────
echo ""
echo "── Brewer catalog ──"

echo "10. GET /brewers/search?q=stone"
set -l r10 (curl_json "$BASE_URL/brewers/search?q=stone")
check "status 200" $r10[2] "200"
if test "$r10[2]" = "200"
    set -l cnt (echo $r10[1] | jq 'length')
    check "returns results" (test $cnt -gt 0; and echo ok; or echo empty) "ok"
    echo "    results: $cnt brewers"
else
    echo "    error: $r10[1]"
end

echo ""
echo "11. GET /brewers/search (no q — expect 400)"
check "status 400" (curl_code "$BASE_URL/brewers/search") "400"

echo ""
echo "12. GET /brewers/$BREWER_ID/beers"
if test -n "$BREWER_ID" -a "$BREWER_ID" != "null"
    set -l r12 (curl_json "$BASE_URL/brewers/$BREWER_ID/beers")
    check "status 200" $r12[2] "200"
    if test "$r12[2]" = "200"
        set -l cnt (echo $r12[1] | jq 'length')
        check "returns results" (test $cnt -gt 0; and echo ok; or echo empty) "ok"
        echo "    results: $cnt beers"
    else
        echo "    error: $r12[1]"
    end
else
    echo "  ⚠ skipped (no brewerId from step 8)"
    set -g FAIL (math $FAIL + 1)
end

echo ""
echo "13. GET /brewers/unknown-id/beers (expect 404)"
check "status 404" (curl_code "$BASE_URL/brewers/unknown-id/beers") "404"

# ── Room lifecycle ─────────────────────────────────────────────────────────────
echo ""
echo "── Room lifecycle ──"

echo "14. POST /rooms"
set -l r14 (curl_json -X POST "$BASE_URL/rooms" \
  -H "Content-Type: application/json" \
  -d '{"displayName":"TestHost"}')
check "status 201" $r14[2] "201"
set ROOM_CODE (echo $r14[1] | jq -r '.room.code')
set PARTICIPANT_ID (echo $r14[1] | jq -r '.participant.id')
check "room.code length 6" (string length $ROOM_CODE) "6"
check "participant.id present" (test -n "$PARTICIPANT_ID" -a "$PARTICIPANT_ID" != "null"; and echo ok; or echo missing) "ok"
echo "    room_code=$ROOM_CODE  participant_id=$PARTICIPANT_ID"

echo ""
echo "15. POST /rooms (missing displayName — expect 400)"
check "status 400" (curl_code -X POST "$BASE_URL/rooms" \
  -H "Content-Type: application/json" \
  -d '{}') "400"

echo ""
echo "16. GET /rooms (wrong method — expect 405)"
check "status 405" (curl_code "$BASE_URL/rooms") "405"

echo ""
echo "17. GET /rooms/$ROOM_CODE"
set -l r17 (curl_json "$BASE_URL/rooms/$ROOM_CODE")
check "status 200" $r17[2] "200"
if test "$r17[2]" = "200"
    check "room.code matches" (echo $r17[1] | jq -r '.room.code') "$ROOM_CODE"
    check "participants array present" (echo $r17[1] | jq 'has("participants")') "true"
    check "nominations array present" (echo $r17[1] | jq 'has("nominations")') "true"
else
    echo "    error: $r17[1]"
end

echo ""
echo "18. GET /rooms/NOROOM (expect 404)"
check "status 404" (curl_code "$BASE_URL/rooms/NOROOM") "404"

# ── Nominations ────────────────────────────────────────────────────────────────
echo ""
echo "── Nominations ──"

echo "19. POST /rooms/$ROOM_CODE/nominations"
set -l r19 (curl_json -X POST "$BASE_URL/rooms/$ROOM_CODE/nominations" \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\",\"beerName\":\"Punk IPA\",\"beerStyle\":\"IPA\",\"abv\":5.6,\"ibu\":35,\"brewerName\":\"BrewDog\"}")
check "status 201" $r19[2] "201"
if test "$r19[2]" != "201"
    echo "    error: $r19[1]"
end

echo ""
echo "20. POST /rooms/$ROOM_CODE/nominations (missing beerId — expect 400)"
check "status 400" (curl_code -X POST "$BASE_URL/rooms/$ROOM_CODE/nominations" \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\"}") "400"

echo ""
echo "21. POST /rooms/$ROOM_CODE/nominations (duplicate — expect 409)"
check "status 409" (curl_code -X POST "$BASE_URL/rooms/$ROOM_CODE/nominations" \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\",\"beerName\":\"Punk IPA\"}") "409"

echo ""
echo "22. DELETE /rooms/$ROOM_CODE/nominations/$BEER_ID"
check "status 204" (curl_code -X DELETE "$BASE_URL/rooms/$ROOM_CODE/nominations/$BEER_ID") "204"

echo ""
echo "23. DELETE /rooms/$ROOM_CODE/nominations/unknown-id (expect 404)"
check "status 404" (curl_code -X DELETE "$BASE_URL/rooms/$ROOM_CODE/nominations/unknown-id") "404"

echo ""
echo "24. POST /rooms/$ROOM_CODE/nominations (re-nominate after retract)"
set -l r24 (curl_json -X POST "$BASE_URL/rooms/$ROOM_CODE/nominations" \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\",\"beerName\":\"Punk IPA\",\"beerStyle\":\"IPA\",\"abv\":5.6,\"ibu\":35,\"brewerName\":\"BrewDog\"}")
check "status 201" $r24[2] "201"
if test "$r24[2]" != "201"
    echo "    error: $r24[1]"
end

# ── Votes ──────────────────────────────────────────────────────────────────────
echo ""
echo "── Votes ──"

echo "25. POST /rooms/$ROOM_CODE/votes"
set -l r25 (curl_json -X POST "$BASE_URL/rooms/$ROOM_CODE/votes" \
  -H "Content-Type: application/json" \
  -d "{\"participantId\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\"}")
check "status 201" $r25[2] "201"
if test "$r25[2]" != "201"
    echo "    error: $r25[1]"
end

echo ""
echo "26. POST /rooms/$ROOM_CODE/votes (missing fields — expect 400)"
check "status 400" (curl_code -X POST "$BASE_URL/rooms/$ROOM_CODE/votes" \
  -H "Content-Type: application/json" \
  -d "{\"participantId\":\"$PARTICIPANT_ID\"}") "400"

echo ""
echo "27. POST /rooms/$ROOM_CODE/votes (duplicate — expect 409)"
check "status 409" (curl_code -X POST "$BASE_URL/rooms/$ROOM_CODE/votes" \
  -H "Content-Type: application/json" \
  -d "{\"participantId\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\"}") "409"

# ── Close room ─────────────────────────────────────────────────────────────────
echo ""
echo "── Close room ──"

echo "28. POST /rooms/$ROOM_CODE/close"
set -l r28 (curl_json -X POST "$BASE_URL/rooms/$ROOM_CODE/close")
check "status 200" $r28[2] "200"
if test "$r28[2]" = "200"
    set -l winner_id (echo $r28[1] | jq -r '.winnerBeerId')
    check "winnerBeerId matches" $winner_id $BEER_ID
else
    echo "    error: $r28[1]"
    set -g FAIL (math $FAIL + 1)
end

echo ""
echo "29. POST /rooms/<empty>/close (no votes — expect 422)"
set -l r29_room (curl_json -X POST "$BASE_URL/rooms" \
  -H "Content-Type: application/json" \
  -d '{"displayName":"EmptyHost"}')
set -l empty_code (echo $r29_room[1] | jq -r '.room.code')
check "status 422" (curl_code -X POST "$BASE_URL/rooms/$empty_code/close") "422"

# ── Summary ────────────────────────────────────────────────────────────────────
echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="
echo ""

if test $FAIL -gt 0
    exit 1
end
