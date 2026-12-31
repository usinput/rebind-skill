local U = bench_util
bench_task({
  id = "os-open-file",
  domain = "os",
  apps = { "TextEdit" },
  budget = U.ONE,
  goal = "open report.txt from the RebindBench/os-open-file folder in my home folder in TextEdit",
  setup = function(t)
    U.sh(`printf 'Quarterly report\n' > {U.q(t.dir .. "/report.txt")}`)
  end,
  reference = {
    {
      app = "TextEdit",
      steps = {
        function()
          rb.system.exec_detached("open", {
            args = {
              "-a",
              "TextEdit",
              BENCH_DIR .. "/os-open-file/report.txt",
            },
          })
          rb.sleep(1500)
        end,
      },
    },
  },
  check = function(t)
    for _, w in U.new_windows(t.id, "TextEdit") do
      if string.find(w.title, "report.txt", 1, true) then
        return true
      end
    end
    return false, "no TextEdit window shows report.txt"
  end,
})
