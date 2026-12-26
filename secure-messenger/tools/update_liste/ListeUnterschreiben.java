import java.io.Console;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.UnrecoverableKeyException;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collections;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/**
 * Stellt die unterschriebene Liste einer Fassung aus, der jedes BitDM glaubt
 * (app/lib/core/update/update_liste.dart).
 *
 * <pre>
 * java ListeUnterschreiben.java --speicher DATEI.jks 3.0.0 ORDNER
 * java ListeUnterschreiben.java --speicher DATEI.jks --verlaengern 3.0.0 ORDNER
 * </pre>
 *
 * NUR FUER HENRIK, AUF SEINEM RECHNER, IN SEINEM TERMINAL. Der Schluessel ist der, mit dem er auch
 * die APK unterschreibt. Das Kennwort fragt dieses Programm selbst und verdeckt. Es nimmt es nicht
 * als Argument und nicht aus einer Datei, schreibt es nirgends hin und schickt nichts ins Netz.
 *
 * OHNE ZUSATZPAKETE, eine Datei, ab Java 17: wer etwas unterschreibt, soll lesen koennen, womit.
 */
public class ListeUnterschreiben {
  /** SHA-256 des Zertifikats, wie `AllowedAPKSigningKeys` in fdroid/com.bitdm.bitdm.yml. */
  static final String HENRIK = "e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063";

  /** Danach muss die Liste verlaengert werden, wenn die Fassung dann noch die neueste ist. */
  static final int TAGE = 180;

  static final long HOECHSTENS = 200_000_000L;

  /** Wie in app/lib/core/update/update_art.dart. */
  static Map<String, String> namen(String fassung) {
    Map<String, String> m = new LinkedHashMap<>();
    m.put("windows-setup", "bitdm-windows-setup-" + fassung + ".exe");
    m.put("linux-x64", "bitdm-linux-x64-" + fassung + ".tar.gz");
    m.put("mac", "BitDM-" + fassung + "-mac.dmg");
    m.put("android", "bitdm-" + fassung + ".apk");
    return m;
  }

  static class Abbruch extends Exception {
    Abbruch(String warum) {
      super(warum);
    }
  }

  public static void main(String[] args) throws Exception {
    try {
      los(args);
    } catch (Abbruch e) {
      System.err.println("\nAbgebrochen: " + e.getMessage() + "\nEs wurde nichts geschrieben.");
      System.exit(1);
    }
  }

  static void los(String[] args) throws Exception {
    Path speicher = null;
    String abdruck = HENRIK;
    int tage = TAGE;
    boolean verlaengern = false;
    List<String> rest = new ArrayList<>();
    for (int i = 0; i < args.length; i++) {
      switch (args[i]) {
        case "--speicher" -> speicher = Path.of(args[++i]);
        // Nur fuer den Test mit einem Wegwerf-Schluessel. Kein BitDM da draussen glaubt ihm.
        case "--probe-zertifikat" -> abdruck = args[++i];
        case "--tage" -> tage = Integer.parseInt(args[++i]);
        case "--verlaengern" -> verlaengern = true;
        default -> rest.add(args[i]);
      }
    }
    if (speicher == null || rest.size() != 2) {
      throw new Abbruch(
          "So geht es: java ListeUnterschreiben.java --speicher <Datei.jks> [--verlaengern] [--tage 180] <Fassung> <Ordner>");
    }
    String fassung = rest.get(0);
    Path ordner = Path.of(rest.get(1));
    if (!fassung.matches("[0-9]{1,4}\\.[0-9]{1,4}\\.[0-9]{1,4}")) {
      throw new Abbruch("\"" + fassung + "\" ist keine Fassung wie 3.0.1.");
    }
    if (!Files.isRegularFile(speicher)) throw new Abbruch("Kein Schlüsselspeicher: " + speicher);
    if (!Files.isDirectory(ordner)) throw new Abbruch("Kein Ordner: " + ordner);
    Console konsole = System.console();
    if (konsole == null) {
      throw new Abbruch("Bitte direkt in einem Terminal starten, sonst geht das Kennwort nicht verdeckt.");
    }

    if (tage < 1 || tage > 400) throw new Abbruch("Die Liste gilt 1 bis 400 Tage.");
    String gueltigBis = LocalDate.now(ZoneOffset.UTC).plusDays(tage).toString();
    Path ziel = ordner.resolve("liste");
    String alt = null;
    if (verlaengern) {
      if (!Files.isRegularFile(ziel)) throw new Abbruch("Hier liegt keine Liste: " + ziel);
      alt = Files.readString(ziel, StandardCharsets.ISO_8859_1);
    }
    String text = verlaengern
        ? verlaengert(alt, fassung, gueltigBis)
        : neu(ordner, fassung, gueltigBis, abdruck, konsole);

    konsole.printf("%nDas unterschreibst du:%n%n%s%n", text);
    String getippt = konsole.readLine("Stimmt alles? Dann tipp die Fassung ab: ");
    if (getippt == null || !getippt.trim().equals(fassung)) throw new Abbruch("nicht bestätigt.");

    byte[] daten = text.getBytes(StandardCharsets.US_ASCII);
    String zeile = unterschreibe(daten, alt, speicher, abdruck, konsole);

    // Erst daneben, dann umbenennen: eine halbe Liste soll niemand hochladen koennen.
    Path halb = ordner.resolve("liste.neu");
    Files.write(halb, (text + zeile).getBytes(StandardCharsets.US_ASCII));
    Files.move(halb, ziel, StandardCopyOption.REPLACE_EXISTING);
    konsole.printf("%nFertig: %s%nSie gilt bis zum %s.%n", ziel.toAbsolutePath(), gueltigBis);
  }

  /** Eine neue Liste aus den Dateien in [ordner]. */
  static String neu(Path ordner, String fassung, String gueltigBis, String abdruck, Console konsole)
      throws Exception {
    StringBuilder s = new StringBuilder("BitDM-Update 1\nfassung " + fassung + "\ngueltig-bis " + gueltigBis + "\n");
    int zahl = 0;
    for (Map.Entry<String, String> e : namen(fassung).entrySet()) {
      Path datei = ordner.resolve(e.getValue());
      if (!Files.isRegularFile(datei)) {
        konsole.printf("%nEs fehlt: %s%nOhne sie sehen alle auf \"%s\" nur den Hinweis und laden selbst.%n",
            datei.getFileName(), e.getKey());
        String a = konsole.readLine("Trotzdem weiter? (j/n) ");
        if (a == null || !a.trim().equalsIgnoreCase("j")) throw new Abbruch("Es fehlt eine Datei.");
        continue;
      }
      long groesse = Files.size(datei);
      if (groesse < 1 || groesse > HOECHSTENS) {
        throw new Abbruch(datei.getFileName() + " ist leer oder über 200 MB groß.");
      }
      String sha = sha256(datei);
      vergleichePruefsumme(datei, sha);
      if (e.getKey().equals("android")) pruefeApk(datei, abdruck);
      s.append("datei ").append(e.getKey()).append(' ').append(e.getValue()).append(' ')
          .append(groesse).append(' ').append(sha).append('\n');
      zahl++;
    }
    if (zahl == 0) throw new Abbruch("In " + ordner + " liegt keine Datei der Fassung " + fassung + ".");
    return s.append("ende\n").toString();
  }

  /** Dieselbe Liste mit neuem Datum. Die Dateien muessen dafuer nicht mehr da sein. */
  static String verlaengert(String alt, String fassung, String gueltigBis) throws Exception {
    int ende = alt.indexOf("\nende\n");
    if (ende < 0 || !alt.startsWith("BitDM-Update 1\nfassung " + fassung + "\ngueltig-bis ")) {
      throw new Abbruch("Das ist keine Liste zu " + fassung + ".");
    }
    return alt.substring(0, ende + 6).replaceFirst("\ngueltig-bis [0-9-]+\n", "\ngueltig-bis " + gueltigBis + "\n");
  }

  /**
   * WER EINE LISTE VERLAENGERT, unterschreibt Pruefwerte, die er nicht selbst gerechnet hat. Kam sie
   * vom Server, haette sie dort jemand aendern koennen. Also muss sie noch die eigene Unterschrift
   * tragen.
   */
  static void pruefeAlte(String alt, Certificate z, String kennung) throws Exception {
    int ende = alt.indexOf("\nende\n") + 6;
    for (String zeile : alt.substring(ende).split("\n")) {
      if (!zeile.startsWith("unterschrift " + kennung + " ")) continue;
      Signature s = Signature.getInstance("SHA256withRSA");
      s.initVerify(z);
      s.update(alt.substring(0, ende).getBytes(StandardCharsets.ISO_8859_1));
      try {
        if (s.verify(Base64.getDecoder().decode(zeile.substring(22)))) return;
      } catch (IllegalArgumentException | java.security.SignatureException e) {
        // Dann ist es keine.
      }
    }
    throw new Abbruch("Die alte Liste trägt nicht deine Unterschrift. Jemand kann sie geändert haben. "
        + "Stell sie aus den Dateien neu aus.");
  }

  static String unterschreibe(byte[] daten, String alt, Path speicher, String abdruck, Console konsole)
      throws Exception {
    char[] kennwort = konsole.readPassword("Kennwort des Schlüsselspeichers (man sieht nichts): ");
    if (kennwort == null || kennwort.length == 0) throw new Abbruch("kein Kennwort.");
    try {
      KeyStore ks;
      try {
        ks = KeyStore.getInstance(speicher.toFile(), kennwort);
      } catch (IOException e) {
        throw new Abbruch("Das Kennwort passt nicht, oder die Datei ist kein Schlüsselspeicher.");
      }
      for (String alias : Collections.list(ks.aliases())) {
        Certificate z = ks.getCertificate(alias);
        // NUR DER EINE. Ein anderer Schluessel im selben Speicher taugt nicht, und BitDM nähme
        // seine Listen nicht an.
        if (!ks.isKeyEntry(alias) || z == null || !hex(sha256(z.getEncoded())).equals(abdruck)) continue;
        if (alt != null) pruefeAlte(alt, z, abdruck.substring(0, 8));
        PrivateKey k = schluessel(ks, alias, kennwort, konsole);
        Signature s = Signature.getInstance("SHA256withRSA");
        s.initSign(k);
        s.update(daten);
        byte[] u = s.sign();
        // Gegenprobe mit dem Zertifikat, bevor etwas geschrieben wird.
        s.initVerify(z);
        s.update(daten);
        if (!s.verify(u)) throw new Abbruch("Schlüssel und Zertifikat passen nicht zusammen.");
        return "unterschrift " + abdruck.substring(0, 8) + " " + Base64.getEncoder().encodeToString(u) + "\n";
      }
      throw new Abbruch("In diesem Speicher liegt nicht der Schlüssel von BitDM (" + abdruck.substring(0, 8) + "…).");
    } finally {
      Arrays.fill(kennwort, '\0');
    }
  }

  /** Meist gilt fuer den Schluessel dasselbe Kennwort wie fuer den Speicher. */
  static PrivateKey schluessel(KeyStore ks, String alias, char[] kennwort, Console konsole) throws Exception {
    try {
      return (PrivateKey) ks.getKey(alias, kennwort);
    } catch (UnrecoverableKeyException e) {
      char[] zweites = konsole.readPassword("Kennwort des Schlüssels \"%s\": ", alias);
      try {
        return (PrivateKey) ks.getKey(alias, zweites == null ? new char[0] : zweites);
      } catch (UnrecoverableKeyException e2) {
        throw new Abbruch("Das Kennwort des Schlüssels passt nicht.");
      } finally {
        if (zweites != null) Arrays.fill(zweites, '\0');
      }
    }
  }

  /** Liegt vom Bau eine Pruefsumme daneben, muss sie stimmen. */
  static void vergleichePruefsumme(Path datei, String sha) throws Exception {
    Path neben = datei.resolveSibling(datei.getFileName() + ".sha256");
    if (!Files.isRegularFile(neben)) return;
    if (!Files.readString(neben).trim().toLowerCase().startsWith(sha)) {
      throw new Abbruch(datei.getFileName() + " passt nicht zu " + neben.getFileName() + ".");
    }
  }

  /** Eine APK ohne Unterschrift naehme kein Android an. */
  static void pruefeApk(Path apk, String abdruck) throws Exception {
    try (ZipFile z = new ZipFile(apk.toFile())) {
      for (ZipEntry e : Collections.list(z.entries())) {
        if (!e.getName().matches("META-INF/[^/]+\\.RSA")) continue;
        try (InputStream in = z.getInputStream(e)) {
          Certificate c = CertificateFactory.getInstance("X.509").generateCertPath(in, "PKCS7").getCertificates().get(0);
          if (hex(sha256(c.getEncoded())).equals(abdruck)) return;
        }
      }
    } catch (IOException e) {
      throw new Abbruch(apk.getFileName() + " ist keine APK.");
    }
    throw new Abbruch(apk.getFileName() + " ist nicht mit dem Schlüssel von BitDM unterschrieben. Erst die APK, dann die Liste.");
  }

  static String sha256(Path datei) throws Exception {
    MessageDigest m = MessageDigest.getInstance("SHA-256");
    try (InputStream in = Files.newInputStream(datei)) {
      byte[] b = new byte[1 << 16];
      for (int n; (n = in.read(b)) > 0;) m.update(b, 0, n);
    }
    return hex(m.digest());
  }

  static byte[] sha256(byte[] b) throws Exception {
    return MessageDigest.getInstance("SHA-256").digest(b);
  }

  static String hex(byte[] b) {
    return HexFormat.of().formatHex(b);
  }
}
