//! How big the device in a window is. The settings of the device (java/tinydroid/Setup.java) say of which shape, and how big text and buttons are on it; the monitor says how much room
//! there is. Pixels and dots per inch, held upright.
pub type Size = (i32, i32, i32);
/// Usual screens, the largest first: as most phones, 360 points wide. The last one is for a monitor that none fits on, and the window makes it smaller if it has to.
const PHONE: [Size; 6] = [(720, 1280, 320), (600, 1066, 266), (540, 960, 240), (480, 854, 213), (432, 768, 192), (360, 640, 160)];
/// As newer phones
const TALL: [Size; 7] = [(720, 1600, 320), (600, 1334, 266), (540, 1200, 240), (480, 1068, 213), (432, 960, 192), (396, 880, 176), (360, 800, 160)];
/// 600 points wide: from there on apps have pages for tablets
const TABLET: [Size; 6] = [(1200, 1600, 320), (960, 1280, 256), (900, 1200, 240), (768, 1024, 204), (660, 880, 176), (600, 800, 160)];

fn said<'a>(set: &'a str, k: &str) -> Option<&'a str> { set.lines().find_map(|l| l.strip_prefix(k)?.strip_prefix('=')) }
/// "1080x1920@480", if that is a device that somebody can use: the settings must stay within reach, because it is changed back there
fn own(s: &str) -> Option<Size> {
    let (w, r) = s.split_once('x')?;
    let (h, d) = r.split_once('@')?;
    let (w, h, d) = (w.parse::<i32>().ok()?, h.parse::<i32>().ok()?, d.parse::<i32>().ok()?);
    let ok = (240..=4096).contains(&w) && (240..=4096).contains(&h) && w * h <= 4 << 20 && (72..=640).contains(&d) && w.min(h) * 160 / d >= 320;
    ok.then_some((w, h, d))
}
/// Has somebody chosen another shape than that of most phones? `set`: what the file with the settings says
#[cfg(any(windows, test))]
pub fn chosen(set: &str) -> bool { said(set, "screen").is_some_and(|s| matches!(s, "tall" | "tablet") || own(s).is_some()) }
/// The largest device of the chosen shape that fits. `fits`: is there room for a window with so many pixels?
pub fn fit(set: &str, mut fits: impl FnMut(i32, i32) -> bool) -> Size {
    let s = said(set, "screen").unwrap_or("");
    if let Some(z) = own(s) { return z; }
    let l: &[Size] = match s { "tall" => &TALL, "tablet" => &TABLET, _ => &PHONE };
    *l.iter().find(|s| fits(s.0, s.1)).unwrap_or(&l[l.len() - 1])
}
/// So many dots an inch, if text and buttons are to be bigger or smaller than usual
pub fn dots(set: &str, dpi: i32) -> i32 { said(set, "scale").and_then(|s| s.parse::<i32>().ok()).filter(|p| (70..=150).contains(p)).map_or(dpi, |p| dpi * p / 100) }

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn a_device_fits_where_there_is_room() {
        let on = |set: &str, w, h| fit(set, |x, y| x <= w && y <= h);
        assert_eq!(on("", 1920, 2000), PHONE[0]);
        assert_eq!(on("fps=60\nscale=130", 600, 960), PHONE[2]);
        assert_eq!(on("", 100, 100), PHONE[5]);
        assert_eq!(on("screen=tall", 1920, 965), (432, 960, 192));
        assert_eq!(on("fps=60\nscreen=tablet\n", 1920, 965), (660, 880, 176));
        assert_eq!(on("screen=tablet", 100, 100), (600, 800, 160));
        // somebody's own size is made smaller by the window
        assert_eq!(on("screen=1080x1920@480", 100, 100), (1080, 1920, 480));
    }
    #[test]
    fn every_shape_is_as_wide_as_apps_expect() {
        for (l, wide) in [(&PHONE[..], 360), (&TALL[..], 360), (&TABLET[..], 600)] {
            for (k, s) in l.iter().enumerate() {
                assert!((wide..wide + 4).contains(&(s.0 * 160 / s.2)), "{s:?}");
                assert!(s.0 % 2 == 0 && s.1 % 2 == 0 && s.0 * s.1 <= 4 << 20 && (k == 0 || s.0 < l[k - 1].0 && s.1 < l[k - 1].1), "{s:?}");
            }
        }
    }
    #[test]
    fn nobody_shuts_himself_out() {
        for s in ["", "x", "1080x1920", "1080x1920@", "0x0@0", "100x1920@160", "1080x1920@640", "4096x4096@320", "99999999999x1@1", "-720x-1280@320", "720x1280@-320", "auto", "TABLET"] { let set = format!("screen={s}"); assert!(!chosen(&set), "{s}"); assert_eq!(fit(&set, |_, _| true), PHONE[0], "{s}"); }
        assert!(chosen("screen=tall") && chosen("net=0\nscreen=1280x800@200") && !chosen("") && !chosen("screens=tall"));
        for (s, n) in [("", 320), ("scale=85", 272), ("scale=130", 416), ("scale=0", 320), ("scale=900", 320), ("scale=x", 320), ("scales=85", 320)] { assert_eq!(dots(s, 320), n, "{s}"); }
    }
}
