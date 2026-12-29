// An IPA is a zip archive with the app in a folder "Payload".
#include "ipa.h"

#include <algorithm>
#include <cerrno>
#include <cstdint>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <stdexcept>
#include <sys/stat.h>
#include <unistd.h>
#include <vector>
#include <zlib.h>

namespace {
struct Entry { std::string name; uint32_t crc = 0, attributes = 0; uint64_t packed = 0, size = 0, at = 0; uint16_t method = 0; };

[[noreturn]] void bad(const std::string &what) { throw std::runtime_error(what + ": " + strerror(errno)); }

struct File {
    int fd;
    explicit File(int fd) : fd(fd) {}
    ~File() { if (fd >= 0) close(fd); }
    File(const File &) = delete; File &operator=(const File &) = delete;
};

struct Fields : std::string {
    template <class T> Fields &add(T v) { append((const char *)&v, sizeof v); return *this; }       // both sides are little-endian
};

class Archive {
    File out; uint64_t at = 0; std::vector<Entry> entries;
    void put(const void *data, size_t size) {
        for (size_t done = 0; done < size;) {
            ssize_t n = write(out.fd, (const char *)data + done, size - done);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0) bad("cannot write the IPA");
            done += (size_t)n;
        }
        at += size;
    }
    static Fields local(const Entry &e) {
        Fields f;
        f.add<uint32_t>(0x04034b50).add<uint16_t>(20).add<uint16_t>(1 << 11 /* names are UTF-8 */).add<uint16_t>(e.method).add<uint16_t>(0).add<uint16_t>(0x21);
        f.add<uint32_t>(e.crc).add<uint32_t>((uint32_t)e.packed).add<uint32_t>((uint32_t)e.size).add<uint16_t>((uint16_t)e.name.size()).add<uint16_t>(0);
        f += e.name; return f;
    }
    Entry &begin(const std::string &name, mode_t mode, uint16_t method) {
        if (name.size() > 0xffff) throw std::runtime_error("a file name is too long for an IPA");
        entries.push_back({}); Entry &e = entries.back();
        e.name = name; e.attributes = (uint32_t)mode << 16 | (S_ISDIR(mode) ? 0x10 : 0); e.at = at; e.method = method;
        Fields f = local(e); put(f.data(), f.size());
        return e;
    }
    void end(const Entry &e) {              // now that the sizes are known
        if (e.size > 0xfffffffe || e.packed > 0xfffffffe) throw std::runtime_error(e.name + " is too large for an IPA");
        Fields f = local(e);
        if (pwrite(out.fd, f.data(), f.size(), (off_t)e.at) != (ssize_t)f.size()) bad("cannot write the IPA");
    }
    void whole(const std::string &name, mode_t mode, const std::string &data) {
        Entry &e = begin(name, mode, 0);
        e.crc = (uint32_t)crc32(0, (const Bytef *)data.data(), (uInt)data.size()); e.packed = e.size = data.size();
        put(data.data(), data.size()); end(e);
    }
    void file(const std::string &name, mode_t mode, const std::string &path) {
        File in(open(path.c_str(), O_RDONLY | O_NOFOLLOW | O_CLOEXEC));
        if (in.fd < 0) bad("cannot read " + path);
        Entry &e = begin(name, mode, 8);
        std::vector<Bytef> from(1 << 18), to(1 << 18);
        struct Packer { z_stream s = {}; ~Packer() { deflateEnd(&s); } } packer; z_stream &s = packer.s;
        if (deflateInit2(&s, 5, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY) != Z_OK) throw std::runtime_error("cannot pack " + name);
        for (bool last = false; !last;) {
            ssize_t n = read(in.fd, from.data(), from.size());
            if (n < 0 && errno == EINTR) continue;
            if (n < 0) bad("cannot read " + path);
            last = !n; e.crc = (uint32_t)crc32(e.crc, from.data(), (uInt)n); e.size += (uint64_t)n;
            s.next_in = from.data(); s.avail_in = (uInt)n;
            do {
                s.next_out = to.data(); s.avail_out = (uInt)to.size();
                if (deflate(&s, last ? Z_FINISH : Z_NO_FLUSH) == Z_STREAM_ERROR) throw std::runtime_error("cannot pack " + name);
                const size_t made = to.size() - s.avail_out; put(to.data(), made); e.packed += made;
            } while (!s.avail_out);
        }
        end(e);
    }
public:
    explicit Archive(const std::string &path) : out(open(path.c_str(), O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600)) { if (out.fd < 0) bad("cannot create the IPA"); }
    void folder(const std::string &path, const std::string &name) {
        struct stat st;
        if (lstat(path.c_str(), &st)) bad("cannot read " + path);
        whole(name + "/", S_IFDIR | 0755, "");
        DIR *d = opendir(path.c_str()); if (!d) bad("cannot read " + path);
        std::vector<std::string> names;
        while (dirent *e = readdir(d)) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) names.push_back(e->d_name);
        closedir(d); std::sort(names.begin(), names.end());
        for (auto &n : names) {
            const std::string from = path + "/" + n, to = name + "/" + n;
            if (lstat(from.c_str(), &st)) bad("cannot read " + from);
            if (S_ISDIR(st.st_mode)) folder(from, to);
            else if (S_ISLNK(st.st_mode)) {
                char target[4096]; ssize_t size = readlink(from.c_str(), target, sizeof target);
                if (size < 0) bad("cannot read " + from);
                whole(to, S_IFLNK | 0755, std::string(target, (size_t)size));
            } else if (S_ISREG(st.st_mode)) file(to, S_IFREG | (st.st_mode & 0111 ? 0755 : 0644), from);
        }
    }
    void finish() {
        const uint64_t start = at;
        for (auto &e : entries) {
            const bool far = e.at >= 0xffffffff; Fields f;
            f.add<uint32_t>(0x02014b50).add<uint16_t>(3 << 8 | (far ? 45 : 20)).add<uint16_t>(far ? 45 : 20).add<uint16_t>(1 << 11).add<uint16_t>(e.method).add<uint16_t>(0).add<uint16_t>(0x21);
            f.add<uint32_t>(e.crc).add<uint32_t>((uint32_t)e.packed).add<uint32_t>((uint32_t)e.size).add<uint16_t>((uint16_t)e.name.size()).add<uint16_t>(far ? 12 : 0);
            f.add<uint16_t>(0).add<uint16_t>(0).add<uint16_t>(0).add<uint32_t>(e.attributes).add<uint32_t>(far ? 0xffffffff : (uint32_t)e.at);
            f += e.name;
            if (far) f.add<uint16_t>(1).add<uint16_t>(8).add<uint64_t>(e.at);
            put(f.data(), f.size());
        }
        const uint64_t size = at - start, count = entries.size(), end = at; Fields f;
        if (count >= 0xffff || start >= 0xffffffff || size >= 0xffffffff) {
            f.add<uint32_t>(0x06064b50).add<uint64_t>(44).add<uint16_t>(3 << 8 | 45).add<uint16_t>(45).add<uint32_t>(0).add<uint32_t>(0).add<uint64_t>(count).add<uint64_t>(count).add<uint64_t>(size).add<uint64_t>(start);
            f.add<uint32_t>(0x07064b50).add<uint32_t>(0).add<uint64_t>(end).add<uint32_t>(1);
        }
        const uint16_t few = (uint16_t)std::min<uint64_t>(count, 0xffff);
        f.add<uint32_t>(0x06054b50).add<uint16_t>(0).add<uint16_t>(0).add<uint16_t>(few).add<uint16_t>(few);
        f.add<uint32_t>((uint32_t)std::min<uint64_t>(size, 0xffffffff)).add<uint32_t>((uint32_t)std::min<uint64_t>(start, 0xffffffff)).add<uint16_t>(0);
        put(f.data(), f.size());
        if (fsync(out.fd)) bad("cannot write the IPA");
    }
};
}  // namespace

void encore_write_ipa(const std::string &app, const std::string &ipa) {
    Archive archive(ipa);
    archive.folder(app, "Payload/" + app.substr(app.rfind('/') + 1));
    archive.finish();
}
