#!/usr/bin/env python3
"""Fetch calendars (iCal links, e.g. Google Calendar's "secret address in
iCal format") and write their events for the dashboard's calendar.

Links:  ~/.local/share/quickshell/calendars.conf   one per line, "#" comments;
        optionally "Name | link" to name the calendar. Keep this file private:
        the links give read access to your calendars. It lives outside the
        dotfiles repo on purpose.
Output: ~/.cache/quickshell/calendar.json

Recurring events are expanded from a month back to four months ahead. A
calendar that fails to download keeps its last known events. Links are never
printed or written to the output.

Needs: python-icalendar, python-recurring-ical-events
"""

import datetime as dt
import json
import os
import sys
import urllib.request

HOME = os.path.expanduser("~")
CONF = os.path.join(os.environ.get("XDG_DATA_HOME", HOME + "/.local/share"), "quickshell", "calendars.conf")
OUT = os.path.join(os.environ.get("XDG_CACHE_HOME", HOME + "/.cache"), "quickshell", "calendar.json")
DAYS_BACK, DAYS_AHEAD = 35, 120


def write(data):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    tmp = OUT + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f)
    os.replace(tmp, OUT)


def read_links():
    links = []
    try:
        with open(CONF) as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                name, _, link = line.rpartition("|")
                links.append((name.strip(), link.strip()))
    except FileNotFoundError:
        pass
    return links


def previous():
    try:
        with open(OUT) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def iso(value, local_tz):
    """(iso string, all_day) for a DTSTART/DTEND value."""
    if isinstance(value, dt.datetime):
        if value.tzinfo is None:
            value = value.replace(tzinfo=local_tz)
        return value.astimezone(local_tz).isoformat(timespec="minutes"), False
    return value.isoformat(), True


def main():
    links = read_links()
    if not links:
        write({"configured": False, "events": [], "calendars": []})
        return

    try:
        import icalendar
        import recurring_ical_events
    except ImportError:
        write({"configured": True, "events": [], "calendars": [],
               "error": "Install python-icalendar and python-recurring-ical-events"})
        return

    old = previous()
    old_events = old.get("events", [])
    old_cals = old.get("calendars", [])
    local_tz = dt.datetime.now().astimezone().tzinfo
    today = dt.date.today()
    start, end = today - dt.timedelta(days=DAYS_BACK), today + dt.timedelta(days=DAYS_AHEAD)

    events, calendars = [], []
    for index, (name, link) in enumerate(links):
        if link.startswith("webcal://"):
            link = "https://" + link[len("webcal://"):]
        try:
            req = urllib.request.Request(link, headers={"User-Agent": "quickshell-calendar"})
            with urllib.request.urlopen(req, timeout=20) as resp:
                cal = icalendar.Calendar.from_ical(resp.read())
            cal_name = name or str(cal.get("X-WR-CALNAME", "")) or f"Calendar {index + 1}"
            for ev in recurring_ical_events.of(cal).between(start, end):
                if ev.get("DTSTART") is None:
                    continue
                s, all_day = iso(ev.get("DTSTART").dt, local_tz)
                if ev.get("DTEND") is not None:
                    e, _ = iso(ev.get("DTEND").dt, local_tz)
                elif ev.get("DURATION") is not None:
                    e, _ = iso(ev.get("DTSTART").dt + ev.get("DURATION").dt, local_tz)
                else:
                    e, _ = iso(ev.get("DTSTART").dt + dt.timedelta(days=1 if all_day else 0), local_tz)
                events.append({
                    "title": str(ev.get("SUMMARY", "")) or "(no title)",
                    "location": str(ev.get("LOCATION", "")),
                    "start": s, "end": e, "allDay": all_day,
                    "calendar": index,
                })
            calendars.append({"name": cal_name, "error": ""})
        except Exception as exc:  # network, parse: keep what we had
            events += [e for e in old_events if e.get("calendar") == index]
            prev_name = old_cals[index]["name"] if index < len(old_cals) else ""
            calendars.append({"name": name or prev_name or f"Calendar {index + 1}",
                              "error": type(exc).__name__})

    events.sort(key=lambda e: (e["start"][:10], not e["allDay"], e["start"]))
    write({"configured": True, "events": events, "calendars": calendars,
           "updated": dt.datetime.now(local_tz).isoformat(timespec="minutes")})


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"calendar-sync: {type(exc).__name__}", file=sys.stderr)
        sys.exit(1)
