//! Deck layout tests: below by default, hop above at the bottom edge.

use super::*;

#[test]
fn test_deck_sits_below_when_there_is_room() {
    // A 100px magnifier topped at 300 in a 1000px buffer: deck below.
    assert_eq!(deck_origin_y(300, 100, 1000), 300 + 100 + DECK_GAP);
}

#[test]
fn test_deck_hops_above_at_the_bottom_edge() {
    // Magnifier bottom at 990, 10px left below — a 14px swatch does not fit → above.
    let y = deck_origin_y(890, 100, 1000);
    assert_eq!(y, 890 - DECK_GAP - DECK_BOX as i32);
    assert!(y + DECK_BOX as i32 <= 890, "deck must end above the magnifier top");
}

#[test]
fn test_deck_boundary_is_inclusive() {
    // Exactly enough: magnifier bottom + gap + swatch == buffer height → stays below.
    let buf_h = 1000usize;
    let top = buf_h as i32 - 100 - DECK_GAP - DECK_BOX as i32;
    assert_eq!(deck_origin_y(top, 100, buf_h), top + 100 + DECK_GAP);
    // One pixel lower — no longer fits.
    assert_eq!(deck_origin_y(top + 1, 100, buf_h), top + 1 - DECK_GAP - DECK_BOX as i32);
}

#[test]
fn test_deck_stays_below_when_above_is_impossible_too() {
    // Magnifier taller than the buffer: no room above either — stay below even if
    // clipped: more honest than going negative.
    assert_eq!(deck_origin_y(0, 1000, 500), 1000 + DECK_GAP);
}
