# Cron Mistakes

**20 ways a scheduled job goes wrong, why it happens, and the line that fixes it.**

Cron itself is simple and very reliable. The trouble is around it: a job that runs twice at once, one that stopped in March without anybody noticing, one that works when you start it and does nothing at night. Each entry here shows the broken line, what happens, and a version that works.

Several of them come with a small [demo](demos) that you can run, so you do not have to take our word for it.

## Find your problem

| What you see | Look at |
|---|---|
| It works by hand and not from cron | [1](#1-the-job-cannot-find-its-commands-or-files), [2](#2-a-percent-sign-in-the-command), [18](#18-a-file-in-cron-that-is-never-run) |
| It stopped, and nobody noticed | [4](#4-sending-all-output-to-devnull), [5](#5-hearing-about-failures-only), [6](#6-a-pipe-that-hides-the-failure) |
| The same thing happens twice | [3](#3-two-runs-at-the-same-time), [12](#12-a-time-that-does-not-exist-or-comes-twice), [14](#14-the-same-job-on-every-server), [15](#15-a-job-that-may-not-run-twice) |
| It runs at odd times | [8](#8-a-star-in-the-minute-field), [9](#9-day-of-the-month-and-day-of-the-week), [10](#10-steps-that-do-not-divide-evenly), [11](#11-the-server-lives-in-another-time-zone) |
| The server is slow every hour or at midnight | [3](#3-two-runs-at-the-same-time), [13](#13-everything-at-midnight) |
| It hangs and never finishes | [7](#7-no-time-limit) |
| Some data is missing | [16](#16-counting-on-yesterday), [19](#19-the-machine-was-off) |
| All jobs are gone | [17](#17-a-crontab-that-exists-only-on-the-server) |
| It runs in Kubernetes or GitHub Actions | [20](#20-expecting-the-same-from-other-schedulers) |

If you only have ten minutes, go through [CHECKLIST.md](CHECKLIST.md) with your most important job.

## The five fields

```text
┌───────── minute        0-59
│ ┌─────── hour          0-23
│ │ ┌───── day of month  1-31
│ │ │ ┌─── month         1-12
│ │ │ │ ┌─ day of week   0-7, both 0 and 7 are Sunday
│ │ │ │ │
20 3 * * *  /opt/shop/bin/backup
```

To see when a line will really run, use [crontab.guru](https://crontab.guru/) or the small script in this repo:

```sh
python3 demos/when.py '20 3 * * *'
```

---

## The environment

### 1. The job cannot find its commands or files

```cron
20 3 * * * cd shop && node cleanup.js
```

In your terminal this works. At night, `node` is not found. Your shell reads several files when you log in, and they set up `PATH`, language settings and variables such as `DATABASE_URL`. Cron reads none of them. It starts a plain `/bin/sh` in your home directory with a short environment.

```cron
20 3 * * * cd /opt/shop && /usr/local/bin/node cleanup.js
```

Use full paths for the program and the folder. Load your own variables on purpose, for example in a wrapper script with `. /etc/shop/env`. If you want to see how your job behaves with almost nothing set, try it:

```sh
env -i HOME="$HOME" PATH=/usr/bin:/bin /bin/sh -c 'cd /opt/shop && /usr/local/bin/node cleanup.js'
```

Demo: [empty-environment.sh](demos/empty-environment.sh)

### 2. A percent sign in the command

```cron
0 2 * * * pg_dump shop > /backup/shop-$(date +%F).sql
```

Nothing arrives in `/backup`, because cron cuts the line at the `%`. In a crontab, an unescaped percent sign means a new line, and everything after the first one is passed to the command as input. The [manual](https://man7.org/linux/man-pages/man5/crontab.5.html) says so, in a sentence that most of us find only afterwards.

```cron
0 2 * * * pg_dump shop > /backup/shop-$(date +\%F).sql
```

The better habit is to keep crontab lines short and to put the work in a script. There, `%` is an ordinary character, and you can test and review the file.

## Running and failing

### 3. Two runs at the same time

```cron
*/5 * * * * /opt/shop/bin/sync-orders
```

Normally this takes one minute. One day the other system is slow and it takes seven. Cron does not care whether the last run has finished, so a second one starts. Both are now slower, a third one joins them, and in the end the server is busy with nothing else. Orders may be imported twice as well.

```cron
*/5 * * * * /usr/bin/flock -n /run/lock/sync-orders.lock /opt/shop/bin/sync-orders
```

`flock -n` gives up at once if somebody else holds the lock. The operating system releases it when the process ends, even after a crash, and that is the advantage over a file that you create and delete yourself. The user of the job needs permission to write to the lock's folder.

Demo: [overlap.sh](demos/overlap.sh)

### 4. Sending all output to /dev/null

```cron
0 2 * * * /opt/shop/bin/backup > /dev/null 2>&1
```

You find this ending on half of the internet. It stops the annoying mails, and it also throws away the only message that would have told you that the disk is full.

```cron
0 2 * * * /opt/shop/bin/backup >> /var/log/shop/backup.log 2>&1
```

Keep the output, and let `logrotate` tidy up the file. If you would like to use mail, set `MAILTO` at the top of the crontab and let the job print something only when there is a problem. Then send yourself a test, as many servers cannot send mail at all.

### 5. Hearing about failures only

A job that fails can tell you. A job that never started cannot, and neither can one on a server that has been switched off. So if your monitoring only knows the message "it went wrong", silence looks like success.

Turn it round. The job reports when it is **done**, and something on another machine raises an alarm when that report is late:

```cron
0 2 * * * /opt/shop/bin/backup && curl -fsS -m 10 --retry 3 https://hc-ping.com/your-id > /dev/null
```

[Healthchecks.io](https://healthchecks.io/docs/) does this, and it is [open source](https://github.com/healthchecks/healthchecks), so you can also run it yourself. For a backup, go one step further and check the result: is there a file from today, and is it about as large as yesterday's?

In 2017, GitLab needed its database backups and found none. The backup had been failing because of a version difference, and the mails about it were rejected by the receiver. Their [report](https://about.gitlab.com/blog/postmortem-of-database-outage-of-january-31/) is worth reading.

### 6. A pipe that hides the failure

```sh
pg_dump shop | gzip > /backup/shop.sql.gz && echo "backup ok"
```

The password has changed and `pg_dump` fails. You still get "backup ok" and a neat little file. A pipe reports the result of its **last** command, and `gzip` had no trouble packing nothing.

```bash
#!/usr/bin/env bash
set -euo pipefail

pg_dump shop | gzip > /backup/shop.sql.gz.tmp
mv /backup/shop.sql.gz.tmp /backup/shop.sql.gz
```

With `pipefail`, the script stops if any part of the pipe fails. The second line makes sure that a half-finished file never carries the name of a good one. `set -e` has odd exceptions, which the [Bash FAQ](https://mywiki.wooledge.org/BashFAQ/105) describes, so check important steps yourself.

Demo: [pipe-exit.sh](demos/pipe-exit.sh)

### 7. No time limit

A job asks another server for something, and that server never answers. The job waits. It is still waiting on Thursday. If you have followed number 3, it also holds the lock, and so no other run has started since Monday.

```cron
*/5 * * * * /usr/bin/flock -n /run/lock/sync.lock /usr/bin/timeout -k 30 10m /opt/shop/bin/sync
```

After ten minutes, `timeout` asks the job to stop, and 30 seconds later it kills it. The exit code is 124 if the time ran out, so your log can tell this case apart. Choose a limit that is well above the normal time. And set time limits inside the program too, for each request and each query.

Demo: [time-limit.sh](demos/time-limit.sh)

## The schedule

### 8. A star in the minute field

```cron
* 3 * * * /opt/shop/bin/send-newsletter
```

This was meant to run at three o'clock. It runs at 3:00, 3:01, 3:02 and so on, 60 times. A star means "every", and that includes every minute of the third hour.

```cron
0 3 * * * /opt/shop/bin/send-newsletter
```

### 9. Day of the month and day of the week

```cron
0 9 1-7 * 1 /opt/shop/bin/monthly-report
```

It looks like the first Monday of the month. In fact it runs on **each** of the first seven days, and on **every** Monday. When both day fields are restricted, cron runs the job if either of them matches. All other fields have to match together, so this one surprises nearly everybody.

```cron
0 9 1-7 * * [ "$(date +\%u)" = 1 ] && /opt/shop/bin/monthly-report
```

Now cron takes care of the first seven days, and the command checks for Monday. You can compare the two:

```sh
python3 demos/when.py '0 9 1-7 * 1' 12
```

### 10. Steps that do not divide evenly

```cron
*/45 * * * * /opt/shop/bin/refresh
```

This does not run every 45 minutes. It runs at minute 0 and at minute 45, so the gaps are 45 minutes and then 15. A step starts again with each new hour. The same thing happens with `*/7` in the hour field, or with `*/2` in the day field, which runs on the 31st and again on the 1st.

Use steps that divide the field evenly: 1, 2, 3, 4, 5, 6, 10, 12, 15, 20 or 30 for minutes. For real intervals, a systemd timer with `OnUnitActiveSec=45min` is a better tool.

### 11. The server lives in another time zone

You write `0 9 * * *` for a reminder at nine in the morning. The server is set to UTC, your customers are in Delhi, and the reminder arrives at half past two in the afternoon.

Look at the clock of the server with `date` before you write the line, and put the zone in a comment above it. Some versions of cron understand `CRON_TZ=Asia/Kolkata` in the crontab and others ignore it, so check `man 5 crontab` on that very machine. UTC on all servers is a good rule, as long as everyone knows it.

If each customer should get the mail at nine in their own morning, cron is the wrong place for this. Run the job every 15 minutes and let the program choose for whom it is nine now.

### 12. A time that does not exist, or comes twice

```cron
30 2 * * * /opt/shop/bin/charge-customers
```

In places with summer time, the clock jumps from 2:00 to 3:00 on one night in spring, and there is no 2:30. In autumn there are two of them. What cron does then depends on the version. The [cron(8)](https://man7.org/linux/man-pages/man8/cron.8.html) manual describes special treatment for such small jumps, and in the [crontab(5)](https://man7.org/linux/man-pages/man5/crontab.5.html) manual of the same project you can read that jobs may be left out or run twice.

Do not find out with a job that charges people. Set the server to UTC, or keep away from the hours in which your country changes its clocks. In much of Europe and the USA that means nothing important between midnight and four. Number 15 protects you as well.

### 13. Everything at midnight

`0 0 * * *` is the first thing that comes to mind. It comes to everybody's mind, and so the backup, the reports, the cleanup and the search index all begin in the same second. If you have fifty servers, they also call the same service together.

```cron
17 1 * * * /opt/shop/bin/backup
43 2 * * * /opt/shop/bin/reports
```

Choose odd minutes and spread the jobs out. If many machines share one crontab, add a random pause. Here is a trap inside the trap:

```cron
# does not wait at all on Debian and Ubuntu
17 1 * * * sleep $((RANDOM \% 600)); /opt/shop/bin/backup

# waits for up to ten minutes
SHELL=/bin/bash
17 1 * * * sleep $((RANDOM \% 600)); /opt/shop/bin/backup
```

`RANDOM` belongs to Bash. Cron uses `/bin/sh`, which is a different shell on these systems. There the variable is empty, the sum is 0, and there is no error message.

Demo: [random-in-sh.sh](demos/random-in-sh.sh)

## The work itself

### 14. The same job on every server

You used to have one server, with the crontab on it. Now there are three behind a load balancer, all made from the same image, and customers get the reminder three times. A file lock does not help, since each machine has its own.

You can let one machine do the work, and then you have to remember that when it breaks down. Or let them compete for a lock in the database that they all use. In PostgreSQL:

```sql
SELECT pg_try_advisory_lock(4711);
-- true:  this server does the work, and keeps the connection open while it does
-- false: somebody else is doing it, so stop
```

The [lock](https://www.postgresql.org/docs/current/explicit-locking.html#ADVISORY-LOCKS) is released when the session ends, including after a crash. It only prevents two runs at the same moment. If a job takes two seconds and the clocks differ by five, the second server will find the lock free. So you need number 15 too. Many frameworks have something ready, for example `onOneServer()` in [Laravel](https://laravel.com/docs/scheduling).

### 15. A job that may not run twice

Sooner or later, every job runs twice. Someone starts it again after an error, or a server is restarted in the middle. If that means that 4,000 customers are charged a second time, the fault is in the job.

```sql
CREATE TABLE sent_reminders (
  invoice_id bigint NOT NULL,
  due_day    date   NOT NULL,
  PRIMARY KEY (invoice_id, due_day)
);

-- before sending each reminder
INSERT INTO sent_reminders (invoice_id, due_day)
VALUES (812, '2026-03-14')
ON CONFLICT DO NOTHING
RETURNING invoice_id;
-- one row back: send it. No row back: it has been done already
```

Now a second run finds that the work is done and leaves it alone. There is still a gap: if the program dies between the insert and the sending, one reminder is missing. For reminders, that is usually better than a duplicate. For payments, use the idempotency key that most payment providers offer.

Google's book has a good [chapter on scheduled jobs](https://sre.google/sre-book/distributed-periodic-scheduling/) that discusses the same question, and why skipping a run is often easier to repair than running twice.

### 16. Counting on yesterday

```sql
SELECT * FROM orders WHERE created_at >= now() - interval '1 day';
```

The job runs once a day and takes everything from the last 24 hours. If it does not run on Tuesday, Tuesday's orders are never picked up. If it starts ten minutes late, ten minutes are missing.

Remember how far you got, and continue from there:

```sql
SELECT * FROM orders WHERE id > :last_id ORDER BY id LIMIT 1000;
-- do the work, then save the highest id in the same transaction
```

After three days off, the next run catches up by itself. One detail deserves care: a row with a lower number can become visible after one with a higher number, if its transaction took longer. For data that must be complete, mark each row as processed.

### 17. A crontab that exists only on the server

`crontab -e` opens your jobs. `crontab -r` deletes all of them, without asking, and the two keys are next to each other. And if the server is replaced one day, who will remember that there were eleven jobs on it?

Keep the schedule in your repository and install it when you deploy:

```sh
crontab -l > "$HOME/crontab-before-$(date +%F-%H%M).txt"   # keep the old one
crontab deploy/crontab
```

The second line replaces the whole crontab, so the file has to contain all jobs of this user. The alternative is one file for each application in `/etc/cron.d`. Then every change has an author, a date and a reason.

### 18. A file in cron that is never run

You put `backup.sh` into `/etc/cron.daily` and make it executable. It is never started. On Debian and Ubuntu, that folder is worked through by `run-parts`, which by default only accepts names made of letters, digits, underscores and hyphens. The dot is the problem.

```sh
mv /etc/cron.daily/backup.sh /etc/cron.daily/backup
run-parts --test /etc/cron.daily      # shows what would be run
```

Files in `/etc/cron.d` have traps of their own. They need a user name between the time and the command, and the last line has to end with a newline.

```cron
20 3 * * * shop /opt/shop/bin/cleanup
```

Demo: [dot-in-name.sh](demos/dot-in-name.sh)

### 19. The machine was off

Cron knows only the present. If the server is being restarted at 3:20, the job for 3:20 does not happen, and it is not made up for later. On a laptop that sleeps at night, it never happens at all.

A systemd timer can remember it:

```ini
[Timer]
OnCalendar=*-*-* 03:20:00
Persistent=true
RandomizedDelaySec=10min
```

With `Persistent=true`, a missed run is started as soon as the timer is active again. `anacron` does something similar for daily and weekly jobs. A systemd timer also gives you a log, no overlapping runs of the same service, and `systemctl list-timers`. There is a complete example in [examples](examples).

### 20. Expecting the same from other schedulers

The five fields look the same everywhere. What happens around them does not.

**In a container**, classic cron does not pass on the variables that you gave to the container, and its output does not reach the container's log. [supercronic](https://github.com/aptible/supercronic) was written for this case.

**In Kubernetes**, overlapping runs are allowed by default. The [documentation](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) also says that sometimes two jobs may be created, or none, and that jobs should therefore be safe to repeat. Set at least `concurrencyPolicy: Forbid`, a `timeZone` and a time limit, as in [cronjob.yaml](examples/cronjob.yaml).

**In GitHub Actions**, a scheduled workflow can start late when there is a lot of load, and the start of each hour is such a time. It runs only on the default branch, not more often than every five minutes, and in a public repository it is switched off after 60 days without activity. All of this is in the [documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule). It is fine for a weekly check of your links and a poor choice for invoices.

---

## A wrapper to start with

[examples/safe-job.sh](examples/safe-job.sh) puts numbers 3, 5 and 7 together in one short script: one run at a time, a time limit, a line in the log for start and end, and a report to a monitoring address.

```cron
*/5 * * * * /opt/shop/bin/safe-job.sh sync-orders 10m /opt/shop/bin/sync-orders >> /var/log/shop/cron.log 2>&1
```

Read it before you use it. It is short on purpose.

## Do you need cron at all?

If a job runs every minute to see whether there is something to do, a queue is often the better answer. The work then starts when it arises, failed pieces are tried again, and you can add a second worker. Cron is good at things that belong to a time: the nightly backup, the monthly report, the cleanup.

## Read more

- [crontab(5)](https://man7.org/linux/man-pages/man5/crontab.5.html): the format of the file, with all the exceptions.
- [flock(1)](https://man7.org/linux/man-pages/man1/flock.1.html) and [timeout(1)](https://man7.org/linux/man-pages/man1/timeout.1.html): the two small tools that prevent the most trouble.
- [systemd.timer(5)](https://man7.org/linux/man-pages/man5/systemd.timer.5.html): what timers can do.
- [Distributed Periodic Scheduling](https://sre.google/sre-book/distributed-periodic-scheduling/) (Google SRE book): cron for many machines, and why it is hard.
- [How to do distributed locking](https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html) (Martin Kleppmann): what a lock across machines can and cannot promise.
- [cron](https://wiki.archlinux.org/title/Cron) (ArchWiki): a practical overview, useful on other systems too.
- [ShellCheck](https://www.shellcheck.net/): finds mistakes in shell scripts before the night does.

## Contribute

Has a scheduled job cost you a weekend? [Open an issue](https://github.com/ckgiri/cron-mistakes/issues) and tell us what happened. See [CONTRIBUTING.md](CONTRIBUTING.md).

There is a sister list about [caching mistakes](https://github.com/ckgiri/caching-mistakes).

## License

[MIT](LICENSE)
