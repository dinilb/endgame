// Runs Stockfish's UCI loop in-process. std::cin and std::cout are swapped for
// thread-safe buffers, so no file descriptors are hijacked and lines arrive whole and in order.
#include "sf_bridge.h"
#include "sf/_main.h"

#include <condition_variable>
#include <deque>
#include <iostream>
#include <mutex>
#include <streambuf>
#include <string>
#include <thread>

namespace {

class InBuf : public std::streambuf {
  std::mutex m;
  std::condition_variable cv;
  std::deque<char> q;
  char ch = 0;

 protected:
  int_type underflow() override {
    std::unique_lock<std::mutex> lk(m);
    cv.wait(lk, [&] { return !q.empty(); });
    ch = q.front();
    q.pop_front();
    setg(&ch, &ch, &ch + 1);
    return traits_type::to_int_type(ch);
  }

 public:
  void push(const std::string &s) {
    {
      std::lock_guard<std::mutex> lk(m);
      q.insert(q.end(), s.begin(), s.end());
    }
    cv.notify_one();
  }
};

class OutBuf : public std::streambuf {
  std::mutex m;
  std::string line;
  sf_line_callback cb = nullptr;
  void *ctx = nullptr;

 protected:
  int_type overflow(int_type c) override {
    if (c == traits_type::eof()) return traits_type::not_eof(c);
    std::lock_guard<std::mutex> lk(m);
    put(static_cast<char>(c));
    return c;
  }
  std::streamsize xsputn(const char *s, std::streamsize n) override {
    std::lock_guard<std::mutex> lk(m);
    for (std::streamsize i = 0; i < n; i++) put(s[i]);
    return n;
  }

 private:
  void put(char c) {
    if (c == '\n') {
      if (cb) cb(line.c_str(), ctx);
      line.clear();
    } else {
      line.push_back(c);
    }
  }

 public:
  void set(sf_line_callback c, void *x) { cb = c; ctx = x; }
};

InBuf *inbuf = nullptr;
OutBuf *outbuf = nullptr;
std::once_flag started;

}  // namespace

extern "C" void sf_start(sf_line_callback cb, void *ctx) {
  std::call_once(started, [&] {
    inbuf = new InBuf();
    outbuf = new OutBuf();
    outbuf->set(cb, ctx);
    std::cin.rdbuf(inbuf);
    std::cout.rdbuf(outbuf);
    std::thread([] {
      char name[] = "stockfish";
      char *argv[] = {name, nullptr};
      _main(1, argv);
    }).detach();
  });
}

extern "C" void sf_send(const char *cmd) {
  if (!inbuf) return;
  inbuf->push(std::string(cmd) + "\n");
}
