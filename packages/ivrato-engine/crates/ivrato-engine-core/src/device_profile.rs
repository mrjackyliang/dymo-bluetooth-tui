use std::collections::HashSet;

use serde::{Deserialize, Serialize};
use thiserror::Error;

const MILLIMETER_TOLERANCE: f64 = 0.001;

/// A hardware operation exposed by a device profile.
#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum DeviceCapability {
    Printing,
    Scanning,
    Calibration,
}

/// The editor layout suggested by a fixed print area.
#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum DesignCategory {
    Label,
    Image,
    Custom,
}

/// The color conversion required before transport encoding.
#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum PrintColorMode {
    Color,
    Monochrome,
}

/// An RGB preview color with channels in the inclusive range zero through one.
#[derive(Clone, Copy, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RgbColor {
    pub red: f64,
    pub green: f64,
    pub blue: f64,
}

/// One adapter-approved material appearance.
#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PrintMediaOption {
    pub id: String,
    pub name: String,
    pub preview_color: RgbColor,
    pub is_transparent: bool,
}

/// Physical media surrounding a printable band.
#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PrintMediaLayout {
    pub width_millimeters: f64,
    pub height_millimeters: f64,
    pub leading_margin_millimeters: f64,
    pub trailing_margin_millimeters: f64,
    pub alignment_notice: Option<String>,
    pub options: Vec<PrintMediaOption>,
    pub default_option_id: Option<String>,
}

/// A verified adaptive width selected by device rules rather than user input.
#[derive(Clone, Copy, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PrintWidthRange {
    pub minimum_millimeters: f64,
    pub maximum_millimeters: f64,
}

/// Exact raster accepted by a print adapter.
#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RasterGeometry {
    pub width_pixels: u32,
    pub height_pixels: u32,
    pub horizontal_feed_repeat: u32,
}

/// One verified canvas supplied by a device adapter.
#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PrintArea {
    pub id: String,
    pub name: String,
    pub width_millimeters: f64,
    pub height_millimeters: f64,
    pub default_design_category: DesignCategory,
    pub render_pixels_per_millimeter: f64,
    pub color_mode: PrintColorMode,
    pub raster_geometry: RasterGeometry,
    pub media_layout: Option<PrintMediaLayout>,
    #[serde(default)]
    pub width_range: Option<PrintWidthRange>,
}

/// One adapter-approved scan resolution.
#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ScanMode {
    pub id: String,
    pub name: String,
    pub horizontal_dots_per_inch: u32,
    pub vertical_dots_per_inch: u32,
}

/// Portable device facts consumed by each native Ivrato client.
#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceProfile {
    pub adapter_identifier: String,
    pub display_name: String,
    pub capabilities: Vec<DeviceCapability>,
    pub print_areas: Vec<PrintArea>,
    pub scan_modes: Vec<ScanMode>,
}

impl DeviceProfile {
    /// Checks internal profile consistency before native clients use it.
    pub fn validate(&self) -> Result<(), ValidationError> {
        if self.adapter_identifier.trim().is_empty() {
            return Err(ValidationError::MissingIdentifier {
                field: "adapterIdentifier".to_owned(),
            });
        }

        if self.display_name.trim().is_empty() {
            return Err(ValidationError::MissingIdentifier {
                field: "displayName".to_owned(),
            });
        }

        if self.capabilities.contains(&DeviceCapability::Printing) && self.print_areas.is_empty() {
            return Err(ValidationError::MissingPrintArea);
        }

        if self.capabilities.contains(&DeviceCapability::Scanning) && self.scan_modes.is_empty() {
            return Err(ValidationError::MissingScanMode);
        }

        let mut print_area_ids = HashSet::new();
        for print_area in &self.print_areas {
            if !print_area_ids.insert(print_area.id.as_str()) {
                return Err(ValidationError::DuplicatePrintAreaIdentifier {
                    id: print_area.id.clone(),
                });
            }

            validate_positive_measurement("widthMillimeters", print_area.width_millimeters)?;
            validate_positive_measurement("heightMillimeters", print_area.height_millimeters)?;
            validate_positive_measurement(
                "renderPixelsPerMillimeter",
                print_area.render_pixels_per_millimeter,
            )?;

            if let Some(width_range) = print_area.width_range {
                validate_positive_measurement(
                    "widthRange.minimumMillimeters",
                    width_range.minimum_millimeters,
                )?;
                validate_positive_measurement(
                    "widthRange.maximumMillimeters",
                    width_range.maximum_millimeters,
                )?;

                if width_range.minimum_millimeters - width_range.maximum_millimeters
                    > MILLIMETER_TOLERANCE
                    || print_area.width_millimeters - width_range.minimum_millimeters
                        < -MILLIMETER_TOLERANCE
                    || print_area.width_millimeters - width_range.maximum_millimeters
                        > MILLIMETER_TOLERANCE
                {
                    return Err(ValidationError::InvalidPrintWidthRange {
                        print_area_id: print_area.id.clone(),
                    });
                }
            }

            if print_area.raster_geometry.width_pixels == 0
                || print_area.raster_geometry.height_pixels == 0
                || print_area.raster_geometry.horizontal_feed_repeat == 0
            {
                return Err(ValidationError::InvalidRasterGeometry {
                    print_area_id: print_area.id.clone(),
                });
            }

            if let Some(media_layout) = &print_area.media_layout {
                validate_media_layout(print_area, media_layout)?;
            }
        }

        let mut scan_mode_ids = HashSet::new();
        for scan_mode in &self.scan_modes {
            if !scan_mode_ids.insert(scan_mode.id.as_str()) {
                return Err(ValidationError::DuplicateScanModeIdentifier {
                    id: scan_mode.id.clone(),
                });
            }

            if scan_mode.id.trim().is_empty() {
                return Err(ValidationError::MissingIdentifier {
                    field: "scanMode.id".to_owned(),
                });
            }

            if scan_mode.name.trim().is_empty() {
                return Err(ValidationError::MissingIdentifier {
                    field: "scanMode.name".to_owned(),
                });
            }

            if scan_mode.horizontal_dots_per_inch == 0 || scan_mode.vertical_dots_per_inch == 0 {
                return Err(ValidationError::InvalidScanResolution {
                    scan_mode_id: scan_mode.id.clone(),
                });
            }
        }

        Ok(())
    }

    /// Resolves only exact device-owned dimensions; arbitrary sizes are rejected.
    pub fn print_area_for_exact_dimensions(
        &self,
        width_millimeters: f64,
        height_millimeters: f64,
    ) -> Result<&PrintArea, ValidationError> {
        self.validate()?;

        self.print_areas
            .iter()
            .find(|print_area| {
                let supports_width = print_area.width_range.map_or_else(
                    || approximately_equal(print_area.width_millimeters, width_millimeters),
                    |width_range| {
                        width_millimeters >= width_range.minimum_millimeters - MILLIMETER_TOLERANCE
                            && width_millimeters
                                <= width_range.maximum_millimeters + MILLIMETER_TOLERANCE
                            && is_pixel_aligned(
                                width_millimeters,
                                print_area.render_pixels_per_millimeter,
                            )
                    },
                );

                supports_width
                    && approximately_equal(print_area.height_millimeters, height_millimeters)
            })
            .ok_or(ValidationError::UnsupportedDimensions {
                width_millimeters,
                height_millimeters,
            })
    }

    /// Resolves a stable adapter-defined area identifier.
    pub fn print_area(&self, print_area_id: &str) -> Result<&PrintArea, ValidationError> {
        self.validate()?;

        self.print_areas
            .iter()
            .find(|print_area| print_area.id == print_area_id)
            .ok_or_else(|| ValidationError::UnknownPrintArea {
                id: print_area_id.to_owned(),
            })
    }

    /// Resolves a stable adapter-defined scan mode identifier.
    pub fn scan_mode(&self, scan_mode_id: &str) -> Result<&ScanMode, ValidationError> {
        self.validate()?;

        self.scan_modes
            .iter()
            .find(|scan_mode| scan_mode.id == scan_mode_id)
            .ok_or_else(|| ValidationError::UnknownScanMode {
                id: scan_mode_id.to_owned(),
            })
    }
}

/// A malformed profile or a request outside its verified limits.
#[derive(Clone, Debug, Error, PartialEq)]
pub enum ValidationError {
    #[error("{field} must not be empty")]
    MissingIdentifier { field: String },
    #[error("printing profiles must declare at least one print area")]
    MissingPrintArea,
    #[error("scanning profiles must declare at least one scan mode")]
    MissingScanMode,
    #[error("print area identifier '{id}' is duplicated")]
    DuplicatePrintAreaIdentifier { id: String },
    #[error("scan mode identifier '{id}' is duplicated")]
    DuplicateScanModeIdentifier { id: String },
    #[error("media option identifier '{id}' is duplicated")]
    DuplicateMediaOptionIdentifier { id: String },
    #[error("{field} must be a finite positive measurement")]
    InvalidPositiveMeasurement { field: String },
    #[error("{field} must be a finite nonnegative measurement")]
    InvalidNonnegativeMeasurement { field: String },
    #[error("print area '{print_area_id}' has invalid raster geometry")]
    InvalidRasterGeometry { print_area_id: String },
    #[error("print area '{print_area_id}' has an invalid adaptive width range")]
    InvalidPrintWidthRange { print_area_id: String },
    #[error("scan mode '{scan_mode_id}' has an invalid resolution")]
    InvalidScanResolution { scan_mode_id: String },
    #[error("print area '{print_area_id}' is taller than its physical media")]
    PrintableHeightExceedsMedia { print_area_id: String },
    #[error("print area '{print_area_id}' and its margins do not equal the media width")]
    MediaWidthMismatch { print_area_id: String },
    #[error("default media option '{id}' is not declared")]
    UnknownDefaultMediaOption { id: String },
    #[error("print area '{id}' is not declared by this device")]
    UnknownPrintArea { id: String },
    #[error("scan mode '{id}' is not declared by this device")]
    UnknownScanMode { id: String },
    #[error(
        "the device does not declare a {width_millimeters} mm by {height_millimeters} mm print area"
    )]
    UnsupportedDimensions {
        width_millimeters: f64,
        height_millimeters: f64,
    },
}

fn validate_media_layout(
    print_area: &PrintArea,
    media_layout: &PrintMediaLayout,
) -> Result<(), ValidationError> {
    validate_positive_measurement(
        "mediaLayout.widthMillimeters",
        media_layout.width_millimeters,
    )?;
    validate_positive_measurement(
        "mediaLayout.heightMillimeters",
        media_layout.height_millimeters,
    )?;
    validate_nonnegative_measurement(
        "mediaLayout.leadingMarginMillimeters",
        media_layout.leading_margin_millimeters,
    )?;
    validate_nonnegative_measurement(
        "mediaLayout.trailingMarginMillimeters",
        media_layout.trailing_margin_millimeters,
    )?;

    if print_area.height_millimeters - media_layout.height_millimeters > MILLIMETER_TOLERANCE {
        return Err(ValidationError::PrintableHeightExceedsMedia {
            print_area_id: print_area.id.clone(),
        });
    }

    let composed_width = media_layout.leading_margin_millimeters
        + print_area.width_millimeters
        + media_layout.trailing_margin_millimeters;
    if !approximately_equal(composed_width, media_layout.width_millimeters) {
        return Err(ValidationError::MediaWidthMismatch {
            print_area_id: print_area.id.clone(),
        });
    }

    let mut option_ids = HashSet::new();
    for option in &media_layout.options {
        if !option_ids.insert(option.id.as_str()) {
            return Err(ValidationError::DuplicateMediaOptionIdentifier {
                id: option.id.clone(),
            });
        }

        validate_color(option.preview_color)?;
    }

    if let Some(default_option_id) = &media_layout.default_option_id
        && !option_ids.contains(default_option_id.as_str())
    {
        return Err(ValidationError::UnknownDefaultMediaOption {
            id: default_option_id.clone(),
        });
    }

    Ok(())
}

fn validate_color(color: RgbColor) -> Result<(), ValidationError> {
    for (field, channel) in [
        ("previewColor.red", color.red),
        ("previewColor.green", color.green),
        ("previewColor.blue", color.blue),
    ] {
        if !channel.is_finite() || !(0.0..=1.0).contains(&channel) {
            return Err(ValidationError::InvalidNonnegativeMeasurement {
                field: field.to_owned(),
            });
        }
    }

    Ok(())
}

fn validate_positive_measurement(field: &str, measurement: f64) -> Result<(), ValidationError> {
    if !measurement.is_finite() || measurement <= 0.0 {
        return Err(ValidationError::InvalidPositiveMeasurement {
            field: field.to_owned(),
        });
    }

    Ok(())
}

fn validate_nonnegative_measurement(field: &str, measurement: f64) -> Result<(), ValidationError> {
    if !measurement.is_finite() || measurement < 0.0 {
        return Err(ValidationError::InvalidNonnegativeMeasurement {
            field: field.to_owned(),
        });
    }

    Ok(())
}

fn approximately_equal(left: f64, right: f64) -> bool {
    (left - right).abs() <= MILLIMETER_TOLERANCE
}

fn is_pixel_aligned(measurement: f64, pixels_per_millimeter: f64) -> bool {
    let pixels = measurement * pixels_per_millimeter;
    (pixels - pixels.round()).abs() <= MILLIMETER_TOLERANCE
}

#[cfg(test)]
mod tests {
    use super::*;

    fn valid_profile() -> DeviceProfile {
        DeviceProfile {
            adapter_identifier: "ivrato.test.printer".to_owned(),
            display_name: "Test Printer".to_owned(),
            capabilities: vec![DeviceCapability::Printing],
            print_areas: vec![PrintArea {
                id: "test-area".to_owned(),
                name: "Test area".to_owned(),
                width_millimeters: 10.0,
                height_millimeters: 5.0,
                default_design_category: DesignCategory::Label,
                render_pixels_per_millimeter: 4.0,
                color_mode: PrintColorMode::Monochrome,
                raster_geometry: RasterGeometry {
                    width_pixels: 40,
                    height_pixels: 20,
                    horizontal_feed_repeat: 1,
                },
                media_layout: Some(PrintMediaLayout {
                    width_millimeters: 12.0,
                    height_millimeters: 8.0,
                    leading_margin_millimeters: 1.0,
                    trailing_margin_millimeters: 1.0,
                    alignment_notice: None,
                    options: vec![PrintMediaOption {
                        id: "white".to_owned(),
                        name: "White".to_owned(),
                        preview_color: RgbColor {
                            red: 1.0,
                            green: 1.0,
                            blue: 1.0,
                        },
                        is_transparent: false,
                    }],
                    default_option_id: Some("white".to_owned()),
                }),
                width_range: None,
            }],
            scan_modes: vec![],
        }
    }

    #[test]
    fn accepts_consistent_profile() {
        assert_eq!(valid_profile().validate(), Ok(()));
    }

    #[test]
    fn rejects_dimensions_not_declared_by_device() {
        let profile = valid_profile();
        let result = profile.print_area_for_exact_dimensions(9.0, 5.0);

        assert!(matches!(
            result,
            Err(ValidationError::UnsupportedDimensions { .. })
        ));
    }

    #[test]
    fn rejects_unknown_default_media_option() {
        let mut profile = valid_profile();
        profile.print_areas[0]
            .media_layout
            .as_mut()
            .expect("test profile has media")
            .default_option_id = Some("missing".to_owned());

        assert_eq!(
            profile.validate(),
            Err(ValidationError::UnknownDefaultMediaOption {
                id: "missing".to_owned()
            })
        );
    }

    #[test]
    fn rejects_scanning_profile_without_scan_modes() {
        let mut profile = valid_profile();
        profile.capabilities = vec![DeviceCapability::Scanning];
        profile.print_areas = vec![];

        assert_eq!(profile.validate(), Err(ValidationError::MissingScanMode));
    }
}
