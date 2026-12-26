#!/usr/bin/env python3
"""Shows when a crontab line will run next.

    python3 when.py '0 9 1-7 * 1' 12
    python3 when.py '*/45 * * * *' 5 '2026-03-01 00:00'

Understands numbers, *, lists, ranges and steps, which is enough to see
mistakes 8, 9 and 10. It ignores time zones and the change of clocks.
"""
import sys
from datetime import datetime, timedelta

LIMITS = [(0, 59), (0, 23), (1, 31), (1, 12), (0, 7)]


def values(field, low, high):
    found = set()
    for part in field.split(","):
        span, _, step = part.partition("/")
        if span == "*":
            first, last = low, high
        elif "-" in span:
            first, last = map(int, span.split("-"))
        else:
            first = int(span)
            last = high if step else first
        if not low <= first <= last <= high:
            raise ValueError(f"{part} is outside {low}-{high}")
        found.update(range(first, last + 1, int(step or 1)))
    return found


def next_runs(expression, count=5, start=None):
    fields = expression.split()
    if len(fields) != 5:
        raise ValueError("a schedule has five fields")
    minute, hour, day, month, weekday = (
        values(f, *limit) for f, limit in zip(fields, LIMITS)
    )
    weekday = {d % 7 for d in weekday}
    either = not fields[2].startswith("*") and not fields[4].startswith("*")

    now = (start or datetime.now()).replace(second=0, microsecond=0)
    date = now.replace(hour=0, minute=0)
    runs = []
    for _ in range(366 * 9):
        in_month = date.day in day
        in_week = date.isoweekday() % 7 in weekday
        fits = (in_month or in_week) if either else (in_month and in_week)
        if date.month in month and fits:
            for h in sorted(hour):
                for m in sorted(minute):
                    run = date.replace(hour=h, minute=m)
                    if run >= now:
                        runs.append(run)
                        if len(runs) == count:
                            return runs
        date += timedelta(days=1)
    return runs


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    amount = int(sys.argv[2]) if len(sys.argv) > 2 else 5
    begin = datetime.fromisoformat(sys.argv[3]) if len(sys.argv) > 3 else None
    try:
        for run in next_runs(sys.argv[1], amount, begin):
            print(run.strftime("%a %Y-%m-%d %H:%M"))
    except ValueError as error:
        sys.exit(f"cannot read this schedule: {error}")
