#pragma once
#include <sys/time.h>
#include <time.h>

struct timeb
{
    time_t time;
    unsigned short millitm;
    short timezone;
    short dstflag;
};

static inline int ftime(struct timeb* out)
{
    struct timeval now;
    gettimeofday(&now, 0);
    out->time = now.tv_sec;
    out->millitm = now.tv_usec / 1000;
    out->timezone = 0;
    out->dstflag = 0;
    return 0;
}
