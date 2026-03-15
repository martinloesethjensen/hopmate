#!/usr/bin/env fish
# End-to-end smoke test for the HopMate API.
# Usage: fish scripts/test_api.fish [base_url]
# Requires: curl, jq

if test (count $argv) -gt 0
    set BASE_URL $argv[1]
else
    set BASE_URL "http://localhost:8080"
end

set BEER_ID "bc2170df-eef7-8f6b-205b-63cbfeb4a901"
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

# ── 1. Create room ─────────────────────────────────────────────────────────────
echo "1. POST /rooms"
set -l r1 (curl_json -X POST $BASE_URL/rooms \
  -H "Content-Type: application/json" \
  -d '{"displayName":"TestHost"}')
set -l r1_body $r1[1]
set -l r1_code $r1[2]

check "status 201" $r1_code "201"
set ROOM_CODE (echo $r1_body | jq -r '.room.code')
set PARTICIPANT_ID (echo $r1_body | jq -r '.participant.id')
check "room.code length 6" (string length $ROOM_CODE) "6"
check "participant.id present" (test -n "$PARTICIPANT_ID"; and echo ok; or echo missing) "ok"
echo "    room_code=$ROOM_CODE  participant_id=$PARTICIPANT_ID"

# ── 2. Get room ────────────────────────────────────────────────────────────────
echo ""
echo "2. GET /rooms/$ROOM_CODE"
check "status 200" (curl_code $BASE_URL/rooms/$ROOM_CODE) "200"

# ── 3. Nominate beer ───────────────────────────────────────────────────────────
echo ""
echo "3. POST /rooms/$ROOM_CODE/nominations"
set -l r3 (curl_json -X POST $BASE_URL/rooms/$ROOM_CODE/nominations \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\",\"beerName\":\"Punk IPA\",\"beerStyle\":\"IPA\",\"abv\":5.6,\"ibu\":35,\"brewerName\":\"BrewDog\"}")
check "status 201" $r3[2] "201"
if test "$r3[2]" != "201"
    echo "    error: $r3[1]"
end

# ── 4. Duplicate nomination blocked ───────────────────────────────────────────
echo ""
echo "4. POST /rooms/$ROOM_CODE/nominations (duplicate — expect 409)"
set -l r4_code (curl_code -X POST $BASE_URL/rooms/$ROOM_CODE/nominations \
  -H "Content-Type: application/json" \
  -d "{\"nominatedBy\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\",\"beerName\":\"Punk IPA\"}")
check "status 409" $r4_code "409"

# ── 5. Cast vote ───────────────────────────────────────────────────────────────
echo ""
echo "5. POST /rooms/$ROOM_CODE/votes"
set -l r5 (curl_json -X POST $BASE_URL/rooms/$ROOM_CODE/votes \
  -H "Content-Type: application/json" \
  -d "{\"participantId\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\"}")
check "status 201" $r5[2] "201"
if test "$r5[2]" != "201"
    echo "    error: $r5[1]"
end

# ── 6. Duplicate vote blocked ─────────────────────────────────────────────────
echo ""
echo "6. POST /rooms/$ROOM_CODE/votes (duplicate — expect 409)"
set -l r6_code (curl_code -X POST $BASE_URL/rooms/$ROOM_CODE/votes \
  -H "Content-Type: application/json" \
  -d "{\"participantId\":\"$PARTICIPANT_ID\",\"beerId\":\"$BEER_ID\"}")
check "status 409" $r6_code "409"

# ── 7. Close voting ────────────────────────────────────────────────────────────
echo ""
echo "7. POST /rooms/$ROOM_CODE/close"
set -l r7 (curl_json -X POST $BASE_URL/rooms/$ROOM_CODE/close)
check "status 200" $r7[2] "200"
if test "$r7[2]" = "200"
    set -l winner_id (echo $r7[1] | jq -r '.winnerBeerId')
    check "winnerBeerId matches" $winner_id $BEER_ID
else
    echo "    error: $r7[1]"
    set -g FAIL (math $FAIL + 1)
end

# ── 8. 404 on unknown room ────────────────────────────────────────────────────
echo ""
echo "8. GET /rooms/NOROOM (expect 404)"
check "status 404" (curl_code $BASE_URL/rooms/NOROOM) "404"

# ── Summary ────────────────────────────────────────────────────────────────────
echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="
echo ""

if test $FAIL -gt 0
    exit 1
end
