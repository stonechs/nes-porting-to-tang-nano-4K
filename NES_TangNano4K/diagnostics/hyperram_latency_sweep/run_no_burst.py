"""Build a no-burst latency sweep using fresh data for each case."""
import run_sweep

# Start with the previously passing control, then test the supported range.
run_sweep.CASES = [(7, 0), (3, 0), (4, 0), (5, 0), (6, 0)]

if __name__ == "__main__":
    run_sweep.main()
