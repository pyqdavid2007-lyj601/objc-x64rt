// SPDX-License-Identifier: MIT-0
#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <coroutine>
#include <cstdlib>
#include <memory>
#include <mutex>
#include <numeric>
#include <string>
#include <thread>
#include <vector>

extern "C" unsigned count_local_calls();

namespace {
template<class... Ts> using First = Ts...[0];
static_assert(std::is_same_v<First<int, double>, int>);
std::atomic<int> destroyed;
struct AtShutdown {
  ~AtShutdown() { if (destroyed != 2) std::abort(); }
} check_shutdown;
struct Local { int value = 0; ~Local() { ++destroyed; } };
thread_local Local local;
int initializations;
int shared_value() {
  static int value = [] {
    if (++initializations == 1) throw 1;
    std::this_thread::yield();
    return 42;
  }();
  return value;
}
struct Sum {
  struct promise_type {
    int value;
    Sum get_return_object() { return {std::coroutine_handle<promise_type>::from_promise(*this)}; }
    std::suspend_always initial_suspend() noexcept { return {}; }
    std::suspend_always final_suspend() noexcept { return {}; }
    void return_value(int n) noexcept { value = n; }
    void unhandled_exception() { std::terminate(); }
  };
  std::coroutine_handle<promise_type> handle;
  ~Sum() { handle.destroy(); }
};
Sum sum(const std::vector<int> &input) { co_return std::accumulate(input.begin(), input.end(), 0); }
}

extern "C" int process_samples(const int *input, size_t size) {
  if (size != 3) return -1;
  if (std::thread::hardware_concurrency() != 1 ||
      std::chrono::system_clock::to_time_t(std::chrono::system_clock::now()) <= 0)
    return -4;
  std::vector<int> samples(input, input + size);
  std::mutex mutex;
  std::condition_variable ready;
  auto label = std::make_shared<std::string>("cooperative sample worker");
  bool finished = false;
  std::atomic<unsigned> acknowledged{0};
  try { shared_value(); return -2; } catch (int) {}
  std::thread worker([&] {
    if (count_local_calls() != 1) std::abort();
    local.value = shared_value();
    std::ranges::sort(samples);
    {
      std::lock_guard guard(mutex);
      finished = label->size() == 25 && local.value == 42;
    }
    ready.notify_one();
    acknowledged.wait(0);
  });
  if (shared_value() != 42 || local.value || count_local_calls() != 1) std::abort();
  {
    std::unique_lock guard(mutex);
    ready.wait(guard, [&]{ return finished; });
  }
  acknowledged.store(1);
  acknowledged.notify_one();
  worker.join();
  if (destroyed != 1 || initializations != 2 || samples.front() != 2) return -3;
  auto result = sum(samples);
  result.handle.resume();
  return result.handle.promise().value;
}
