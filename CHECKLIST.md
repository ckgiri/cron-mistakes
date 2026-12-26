# Checklist for one scheduled job

Copy this into your ticket or pull request. The numbers lead to the explanation.

**Will it start?**

- [ ] Full paths for programs and folders ([1](README.md#1-the-job-cannot-find-its-commands-or-files))
- [ ] Tested with an almost empty environment ([1](README.md#1-the-job-cannot-find-its-commands-or-files))
- [ ] No `%` without a backslash in the crontab ([2](README.md#2-a-percent-sign-in-the-command))
- [ ] File name, user field and last newline are right, if it is in `/etc/cron.*` ([18](README.md#18-a-file-in-cron-that-is-never-run))

**Will it start at the right time?**

- [ ] The next five run times have been looked at ([8](README.md#8-a-star-in-the-minute-field), [9](README.md#9-day-of-the-month-and-day-of-the-week), [10](README.md#10-steps-that-do-not-divide-evenly))
- [ ] The time zone is written in a comment ([11](README.md#11-the-server-lives-in-another-time-zone))
- [ ] It is not in the hour in which the clocks change ([12](README.md#12-a-time-that-does-not-exist-or-comes-twice))
- [ ] It does not start at the same minute as everything else ([13](README.md#13-everything-at-midnight))

**What if it goes wrong?**

- [ ] Only one run at a time, on one server and on all of them ([3](README.md#3-two-runs-at-the-same-time), [14](README.md#14-the-same-job-on-every-server))
- [ ] It has a time limit ([7](README.md#7-no-time-limit))
- [ ] The output is kept ([4](README.md#4-sending-all-output-to-devnull))
- [ ] A failure in a pipe is noticed ([6](README.md#6-a-pipe-that-hides-the-failure))
- [ ] Somebody is told if it does **not** run ([5](README.md#5-hearing-about-failures-only))
- [ ] That alarm has been tried out, by switching the job off once

**What if it runs twice, or not at all?**

- [ ] A second run does no harm ([15](README.md#15-a-job-that-may-not-run-twice))
- [ ] The next run catches up on what was missed ([16](README.md#16-counting-on-yesterday), [19](README.md#19-the-machine-was-off))

**Will others find it?**

- [ ] The schedule is in the repository ([17](README.md#17-a-crontab-that-exists-only-on-the-server))
- [ ] A comment says what the job does and whom to ask
