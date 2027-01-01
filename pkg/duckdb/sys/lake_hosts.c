// Blood has no mutable process globals. Keep one owning handle per local
// metadata file here. Every waiting opener and connection group holds a ref.
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

extern void duckdb_close(void **);
typedef struct lake_path {
    char *path;
    struct lake_path *next;
} lake_path;

typedef struct lake_host {
    lake_path *secondary;
    char *path, *options;
    void *database;
    size_t refs, groups;
    pthread_mutex_t attach;
    struct lake_host *next;
} lake_host;

static pthread_mutex_t registry = PTHREAD_MUTEX_INITIALIZER;
static lake_host *hosts;

static char *canonical_path(const char *path) {
    char *full = realpath(path, NULL);
    if (full) return full;
    // The metadata file may not exist until the first ATTACH.
    char *copy = strdup(path);
    if (!copy) return NULL;
    char *base = strrchr(copy, '/');
    if (base) *base++ = 0;
    char *dir = realpath(base ? (*copy ? copy : "/") : ".", NULL);
    if (!base) base = copy;
    if (dir && *base) {
        size_t n = strlen(dir) + strlen(base) + 2;
        full = malloc(n);
        if (full) snprintf(full, n, "%s%s%s", dir, strcmp(dir, "/") ? "/" : "", base);
    }
    free(dir);
    free(copy);
    return full;
}

// Called with registry held. A writable path can belong to one host only,
// even when it appears under a different alias or as an additional ATTACH.
static lake_host *find_host(const char *key) {
    for (lake_host *h = hosts; h; h = h->next) {
        if (!strcmp(h->path, key)) return h;
        for (lake_path *p = h->secondary; p; p = p->next)
            if (!strcmp(p->path, key)) return h;
    }
    return NULL;
}

int32_t blood_lake_reserve(lake_host *h, const char *path) {
    char *key = canonical_path(path);
    if (!key) return 0;
    pthread_mutex_lock(&registry);
    lake_host *owner = find_host(key);
    int32_t ok = owner == h && strcmp(h->path, key) != 0;
    if (!owner) {
        lake_path *p = malloc(sizeof(*p));
        if (p) {
            p->path = key;
            key = NULL;
            p->next = h->secondary;
            h->secondary = p;
            ok = 1;
        }
    }
    pthread_mutex_unlock(&registry);
    free(key);
    return ok;
}

lake_host *blood_lake_acquire(const char *path, const char *options) {
    char *key = canonical_path(path);
    if (!key) return NULL;
    pthread_mutex_lock(&registry);
    lake_host *h = find_host(key);
    if (!h) {
        h = calloc(1, sizeof(*h));
        if (h && (!(h->options = strdup(options)) || pthread_mutex_init(&h->attach, NULL))) {
            free(h->options);
            free(h);
            h = NULL;
        }
        if (h) {
            h->path = key;
            key = NULL;
            h->next = hosts;
            hosts = h;
        }
    } else if (strcmp(h->path, key) || strcmp(h->options, options)) {
        h = NULL;
    }
    free(key);
    if (h) ++h->refs;
    pthread_mutex_unlock(&registry);
    if (h) pthread_mutex_lock(&h->attach);
    return h;
}

void *blood_lake_database(lake_host *h) { return h->database; }
// Only called under the attach lock, after the failed opener disconnected.
// Waiters must never inherit a partially initialized catalog or its secrets.
void blood_lake_discard(lake_host *h) {
    pthread_mutex_lock(&registry);
    if (!h->groups && h->database) duckdb_close(&h->database);
    pthread_mutex_unlock(&registry);
}
void blood_lake_publish(lake_host *h, void *db) { h->database = db; }
void blood_lake_retain(lake_host *h) {
    pthread_mutex_lock(&registry);
    ++h->refs;
    ++h->groups;
    pthread_mutex_unlock(&registry);
}

static void release_ref(lake_host *h, int connection) {
    pthread_mutex_lock(&registry);
    if (connection) --h->groups;
    if (!--h->refs) {
        lake_host **link = &hosts;
        while (*link != h) link = &(*link)->next;
        *link = h->next;
        if (h->database) duckdb_close(&h->database);
        pthread_mutex_destroy(&h->attach);
        while (h->secondary) {
            lake_path *p = h->secondary;
            h->secondary = p->next;
            free(p->path);
            free(p);
        }
        free(h->options);
        free(h->path);
        free(h);
    }
    pthread_mutex_unlock(&registry);
}

void blood_lake_release(lake_host *h) { release_ref(h, 1); }

void blood_lake_finish(lake_host *h) {
    pthread_mutex_unlock(&h->attach);
    release_ref(h, 0);
}
