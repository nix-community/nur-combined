public final class LargeObjectGc {
    private static volatile byte[] survivor;
    private static volatile byte[] temporary;

    public static void main(String[] args) {
        survivor = new byte[128 * 1024];
        survivor[0] = 42;

        for (int i = 0; i < 80; i++) {
            temporary = new byte[128 * 1024];
            temporary[0] = 1;
            temporary = null;
        }
        System.gc();

        if (survivor[0] != 42) {
            throw new AssertionError("Live large object corrupted after GC");
        }
        System.out.println("large object GC passed");
    }
}
