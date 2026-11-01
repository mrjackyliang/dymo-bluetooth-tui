use crate::{
    DesignCategory, DeviceCapability, DeviceProfile, PrintArea, PrintColorMode, PrintMediaLayout,
    PrintMediaOption, PrintWidthRange, RasterGeometry, RgbColor,
};

const ADAPTER_IDENTIFIER: &str = "ivrato.dymo.letratag";
const ADVERTISED_NAME_PREFIX: &str = "Letratag ";
const LOGICAL_DOTS_PER_INCH: f64 = 160.0;

/// Returns the physically measured DYMO LetraTag 200B profile.
pub fn dymo_letratag_200b_profile() -> DeviceProfile {
    DeviceProfile {
        adapter_identifier: ADAPTER_IDENTIFIER.to_owned(),
        display_name: "DYMO LetraTag 200B".to_owned(),
        capabilities: vec![DeviceCapability::Printing],
        print_areas: vec![PrintArea {
            id: "dymo-letratag-calibrated-34mm".to_owned(),
            name: "12 mm continuous label".to_owned(),
            width_millimeters: 15.875,
            height_millimeters: 4.7625,
            default_design_category: DesignCategory::Label,
            render_pixels_per_millimeter: LOGICAL_DOTS_PER_INCH / 25.4,
            color_mode: PrintColorMode::Monochrome,
            raster_geometry: RasterGeometry {
                width_pixels: 100,
                height_pixels: 30,
                horizontal_feed_repeat: 2,
            },
            media_layout: Some(PrintMediaLayout {
                width_millimeters: 33.875,
                height_millimeters: 12.0,
                leading_margin_millimeters: 9.0,
                trailing_margin_millimeters: 9.0,
                alignment_notice: Some(
                    "Print placement may vary slightly from the preview.".to_owned(),
                ),
                options: dymo_media_options(),
                default_option_id: Some("white-paper".to_owned()),
            }),
            width_range: Some(PrintWidthRange {
                minimum_millimeters: 15.875,
                maximum_millimeters: 50.64125,
            }),
        }],
        scan_modes: vec![],
    }
}

/// Extracts the public Bluetooth address encoded in an LT-200B local name.
pub fn parse_dymo_letratag_mac_address(advertised_name: &str) -> Option<String> {
    let name_prefix = advertised_name.get(..ADVERTISED_NAME_PREFIX.len())?;
    if !name_prefix.eq_ignore_ascii_case(ADVERTISED_NAME_PREFIX) {
        return None;
    }

    let compact_address = advertised_name.get(ADVERTISED_NAME_PREFIX.len()..)?.trim();
    if compact_address.len() != 12 || !compact_address.bytes().all(|byte| byte.is_ascii_hexdigit())
    {
        return None;
    }

    let mut address = String::with_capacity(17);
    let address_bytes = compact_address.as_bytes();
    for index in (0..address_bytes.len()).step_by(2) {
        if index > 0 {
            address.push(':');
        }

        address.push(char::from(address_bytes[index]).to_ascii_uppercase());
        address.push(char::from(address_bytes[index + 1]).to_ascii_uppercase());
    }

    Some(address)
}

fn dymo_media_options() -> Vec<PrintMediaOption> {
    vec![
        media_option("white-paper", "White paper", 0.98, 0.98, 0.96, false),
        media_option("white-plastic", "White plastic", 1.0, 1.0, 1.0, false),
        media_option("clear-plastic", "Clear plastic", 0.94, 0.97, 1.0, true),
        media_option("yellow-plastic", "Yellow plastic", 1.0, 0.88, 0.25, false),
        media_option("red-plastic", "Red plastic", 0.88, 0.24, 0.22, false),
        media_option("green-plastic", "Green plastic", 0.30, 0.70, 0.37, false),
        media_option("blue-plastic", "Blue plastic", 0.24, 0.52, 0.88, false),
        media_option(
            "silver-metallic",
            "Silver metallic",
            0.73,
            0.75,
            0.78,
            false,
        ),
        media_option("white-iron-on", "White iron-on", 0.96, 0.96, 0.93, false),
    ]
}

fn media_option(
    id: &str,
    name: &str,
    red: f64,
    green: f64,
    blue: f64,
    is_transparent: bool,
) -> PrintMediaOption {
    PrintMediaOption {
        id: id.to_owned(),
        name: name.to_owned(),
        preview_color: RgbColor { red, green, blue },
        is_transparent,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ValidationError;

    #[test]
    fn verified_profile_is_internally_consistent() {
        assert_eq!(dymo_letratag_200b_profile().validate(), Ok(()));
    }

    #[test]
    fn verified_profile_accepts_width_inside_device_range() {
        let result = dymo_letratag_200b_profile()
            .print_area_for_exact_dimensions(50.64125, 4.7625)
            .map(|print_area| print_area.id.clone());

        assert_eq!(result, Ok("dymo-letratag-calibrated-34mm".to_owned()));
    }

    #[test]
    fn verified_profile_rejects_width_outside_device_range() {
        let result = dymo_letratag_200b_profile()
            .print_area_for_exact_dimensions(50.8, 4.7625)
            .map(|print_area| print_area.id.clone());

        assert!(matches!(
            result,
            Err(ValidationError::UnsupportedDimensions { .. })
        ));
    }

    #[test]
    fn parses_address_from_local_name() {
        assert_eq!(
            parse_dymo_letratag_mac_address("Letratag a1b2c3d4e5f6"),
            Some("A1:B2:C3:D4:E5:F6".to_owned())
        );
    }

    #[test]
    fn rejects_unrelated_or_malformed_local_name() {
        assert_eq!(parse_dymo_letratag_mac_address("Other a1b2c3d4e5f6"), None);
        assert_eq!(parse_dymo_letratag_mac_address("Letratag a1b2"), None);
    }
}
