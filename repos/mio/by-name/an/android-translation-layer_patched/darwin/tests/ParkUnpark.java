import java.util.concurrent.locks.LockSupport;

public class ParkUnpark implements Runnable {
  static volatile boolean unparked;

  public void run() {
    LockSupport.park();
    unparked = true;
  }

  public static void main(String[] args) throws Exception {
    long start = System.nanoTime();
    LockSupport.parkNanos(100_000_000L);
    long elapsedMs = (System.nanoTime() - start) / 1_000_000L;
    System.out.println("parkNanos elapsedMs=" + elapsedMs);
    if (elapsedMs < 50) {
      throw new RuntimeException("parkNanos did not block");
    }

    Thread t = new Thread(new ParkUnpark());
    t.start();
    Thread.sleep(50);
    if (!t.isAlive()) {
      throw new RuntimeException("worker did not park");
    }
    LockSupport.unpark(t);
    t.join(2000);
    if (t.isAlive() || !unparked) {
      throw new RuntimeException("worker did not wake");
    }
    System.out.println("park/unpark passed");
  }
}
