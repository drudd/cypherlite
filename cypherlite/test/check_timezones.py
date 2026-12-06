"""Compare Cypherlite with Python's zoneinfo for every name in a local tzdata wheel.

Run after building with the wheel used by cypherlite/tool/mktzdata.py:
    python cypherlite/test/check_timezones.py <path-to-wheel>
Set CYPHERLITE_LIB to choose a shared library.
"""
import argparse
import io
import json
import sys
import zipfile
from datetime import datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "bindings" / "python"))
import cypherlite

EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)
# Cover early local mean time, historical changes and recurring future rules.
SAMPLES = [datetime(year, month, 15, 12, 34, 56)
           for year in (1850, 1900, 1945, 1970, 2000, 2024, 2050, 2400)
           for month in (1, 4, 7, 10)]


def epoch_seconds(instant):
    delta = instant.astimezone(timezone.utc) - EPOCH
    return delta.days * 86400 + delta.seconds


def transitions(zone, year):
    """Find offset changes independently of the Cypherlite data generator."""
    start = datetime(year, 1, 1, tzinfo=timezone.utc)
    stop = start.replace(year=year + 1)
    while start < stop:
        end = min(stop, start + timedelta(days=3))
        before = start.astimezone(zone).utcoffset()
        if end.astimezone(zone).utcoffset() != before:
            lo, hi = epoch_seconds(start), epoch_seconds(end)
            while hi - lo > 1:
                mid = (lo + hi) // 2
                if (EPOCH + timedelta(seconds=mid)).astimezone(zone).utcoffset() == before:
                    lo = mid
                else:
                    hi = mid
            yield EPOCH + timedelta(seconds=hi)
        start = end


def check_zone(db, name, zone):
    utc_samples = {t.replace(tzinfo=timezone.utc) for t in SAMPLES}
    wall_samples = set(SAMPLES)
    for year in (2024, 2050):
        for instant in transitions(zone, year):
            before = instant - timedelta(seconds=1)
            utc_samples.update((before, instant))
            a = before.astimezone(zone).replace(tzinfo=None) + timedelta(seconds=1)
            b = instant.astimezone(zone).replace(tzinfo=None)
            wall_samples.update((a, b, min(a, b) + abs(b-a)//2, max(a, b)-timedelta(seconds=1)))

    def verify(query, samples, inputs, expected):
        rows = db.execute(query, {"cases": json.dumps(inputs), "zone": name})
        actual = [row[0] for row in rows]
        if len(actual) != len(expected):
            raise AssertionError(f"{name}: expected {len(expected)} results, got {len(actual)}")
        for t, want, got in zip(samples, expected, actual):
            if want != got:
                raise AssertionError(f"{name} at {t}: expected {want}, got {got}")

    utc = sorted(utc_samples)
    verify("""SELECT cypher_getv(cypher_temporal('datetime',
                 json_object('datetime',j.value,'timezone',$zone)),'offsetSeconds')
              FROM json_each($cases) j ORDER BY j.key""",
           utc, [t.strftime("%Y-%m-%dT%H:%M:%SZ") for t in utc],
           [int(t.astimezone(zone).utcoffset().total_seconds()) for t in utc])
    wall = sorted(wall_samples)
    verify("""SELECT cypher_getv(cypher_temporal('datetime',j.value),'epochSeconds')
              FROM json_each($cases) j ORDER BY j.key""",
           wall, [t.isoformat() + "[" + name + "]" for t in wall],
           [epoch_seconds(t.replace(tzinfo=zone, fold=0)) for t in wall])
    return len(utc) + len(wall)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("wheel", type=Path)
    args = parser.parse_args()
    count = 0
    with zipfile.ZipFile(args.wheel) as archive, cypherlite.connect(":memory:") as db:
        names = archive.read("tzdata/zones").decode().splitlines()
        for name in names:
            zone = ZoneInfo.from_file(io.BytesIO(archive.read("tzdata/zoneinfo/" + name)))
            count += check_zone(db, name, zone)
    print(f"{count:,} UTC and local-time checks passed across {len(names)} IANA zone names.")


if __name__ == "__main__":
    main()
