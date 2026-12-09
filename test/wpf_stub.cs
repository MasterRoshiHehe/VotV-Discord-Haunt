namespace System.Windows.Threading {
  public class Dispatcher { public static Dispatcher CurrentDispatcher { get { return new Dispatcher(); } } public static void Run() {} public void BeginInvoke(System.Action a) { a(); } }
  public class DispatcherTimer { public System.TimeSpan Interval; public event System.EventHandler Tick; public void Start() {} public void Stop() {} }
}
namespace System.Windows.Media {
  public class FailArgs : System.EventArgs { public System.Exception ErrorException; }
  public class MediaPlayer { public double Balance, Volume; public event System.EventHandler MediaEnded; public event System.EventHandler<FailArgs> MediaFailed; public void Open(System.Uri u) {} public void Play() {} public void Stop() {} public void Close() {} }
}
