//! What the menu of the window offers, with its words and its keys. What one wants to change is in the quick settings, as in every other window.
use tinydroid_core::tr;

/// What somebody can ask the window to do, from its menu. `P` in a key is Command and `C` is Control.
pub struct Item { pub group: &'static str, pub id: &'static str, pub label: &'static str, pub key: &'static str, pub mods: &'static str }
/// The groups of the menu, the first one below the name of the program, and what is in them; `full`: the window fills the screen
pub fn menu(full: bool) -> ([(&'static str, &'static str); 4], Vec<Item>) {
    let i = |group, id, label, key, mods| Item { group, id, label, key, mods };
    ([("app", "Tinydroid"), ("file", tr!("File")), ("edit", tr!("Edit")), ("device", tr!("Device"))], vec![
        i("app", "hide", tr!("Hide Tinydroid"), "h", "P"),
        i("app", "quit", tr!("Quit Tinydroid"), "q", "P"),
        i("file", "open", tr!("Open APK"), "o", "P"),
        i("edit", "paste", tr!("Paste"), "v", "P"),
        i("device", "back", tr!("Back"), "[", "P"),
        i("device", "home", tr!("Home"), "1", "P"),
        i("device", "quick", tr!("Quick settings"), ",", "P"),
        i("device", "turn", tr!("Rotate screen"), "r", "P"),
        i("device", "full", if full { tr!("Exit full screen") } else { tr!("Full screen") }, "f", "PC"),
        i("device", "meter", tr!("Show FPS"), "F10", ""),
    ])
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn everything_has_a_group_and_a_key_of_its_own() {
        let (g, l) = menu(false);
        for (n, i) in l.iter().enumerate() {
            assert!(g.iter().any(|g| g.0 == i.group) && !i.label.is_empty());
            assert!(l[..n].iter().all(|o| o.id != i.id && (o.key, o.mods) != (i.key, i.mods)), "{}", i.id);
        }
        let full = |on| menu(on).1.into_iter().find(|i| i.id == "full").unwrap().label;
        assert_ne!(full(true), full(false));
    }
}
