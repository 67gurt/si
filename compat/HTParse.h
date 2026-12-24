#pragma once
#include <stdlib.h>
#include <string.h>

#define PARSE_ACCESS 16
#define PARSE_HOST 8
#define PARSE_PATH 4
#define PARSE_ANCHOR 2
#define PARSE_PUNCTUATION 1
#define PARSE_ALL 31

static inline void rbxAppend(char* out, const char* from, size_t length)
{
    strncat(out, from, length);
}

static inline char* HTParse(const char* url, const char* related, int wanted)
{
    const char* cursor = url ? url : "";
    char* out = (char*)calloc(strlen(cursor) + 8, 1);
    size_t scheme = strcspn(cursor, ":/?#");
    (void)related;

    if (scheme > 0 && cursor[scheme] == ':')
    {
        if (wanted & PARSE_ACCESS)
        {
            rbxAppend(out, cursor, scheme);
            if (wanted & PARSE_PUNCTUATION)
                strcat(out, ":");
        }
        cursor += scheme + 1;
    }

    if (cursor[0] == '/' && cursor[1] == '/')
    {
        size_t host = strcspn(cursor + 2, "/?#");
        if (wanted & PARSE_HOST)
        {
            if (wanted & PARSE_PUNCTUATION)
                strcat(out, "//");
            rbxAppend(out, cursor + 2, host);
        }
        cursor += 2 + host;
    }

    if (wanted & PARSE_PATH)
    {
        size_t path = strcspn(cursor, "#");
        const char* start = cursor;
        if (!(wanted & PARSE_PUNCTUATION) && *start == '/')
        {
            ++start;
            --path;
        }
        rbxAppend(out, start, path);
    }

    cursor += strcspn(cursor, "#");
    if ((wanted & PARSE_ANCHOR) && *cursor == '#')
        strcat(out, (wanted & PARSE_PUNCTUATION) ? cursor : cursor + 1);

    return out;
}

static inline char* HTSimplify(char** url)
{
    char* text = *url;
    char* path = strstr(text, "//");
    char* end;
    char* read;
    char* write;

    path = path ? strchr(path + 2, '/') : strchr(text, '/');
    if (!path)
        return text;

    end = path + strcspn(path, "?#");
    read = path;
    write = path;
    while (read < end)
    {
        size_t length = 1;
        while (read + length < end && read[length] != '/')
            ++length;

        if (length == 2 && read[1] == '.')
        {
            if (read + length == end)
                *write++ = '/';
        }
        else if (length == 3 && read[1] == '.' && read[2] == '.')
        {
            while (write > path && *--write != '/')
            {
            }
            if (read + length == end)
                *write++ = '/';
        }
        else
        {
            memmove(write, read, length);
            write += length;
        }
        read += length;
    }
    memmove(write, end, strlen(end) + 1);
    return text;
}
