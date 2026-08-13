enum FieldDataType {
  string,
  doubleType,
  intType,
  boolType,
  categoryPath,
  imageList,
  attributeMap,
}

class ImportFieldDefinition {
  final String key;
  final String header;
  final List<String> businessTypes;
  final bool required;
  final dynamic defaultValue;
  final FieldDataType dataType;
  final String? description;

  const ImportFieldDefinition({
    required this.key,
    required this.header,
    this.businessTypes = const ['retail', 'restaurant'],
    this.required = false,
    this.defaultValue,
    this.dataType = FieldDataType.string,
    this.description,
  });
}

class ImportFieldRegistry {
  static const List<ImportFieldDefinition> fields = [
    // Common / Core
    ImportFieldDefinition(
      key: 'name',
      header: 'Product Name',
      businessTypes: ['retail', 'restaurant'],
      required: true,
      dataType: FieldDataType.string,
      description: 'Primary product or item name',
    ),
    ImportFieldDefinition(
      key: 'category',
      header: 'Category',
      businessTypes: ['retail', 'restaurant'],
      required: true,
      defaultValue: 'General',
      dataType: FieldDataType.categoryPath,
      description: 'Category name or path (e.g. Beverages > Soft Drinks)',
    ),
    ImportFieldDefinition(
      key: 'price',
      header: 'Selling Price',
      businessTypes: ['retail', 'restaurant'],
      required: true,
      defaultValue: 0.0,
      dataType: FieldDataType.doubleType,
      description: 'Customer selling price',
    ),
    ImportFieldDefinition(
      key: 'description',
      header: 'Description',
      businessTypes: ['retail', 'restaurant'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Detailed description, ingredients, or notes',
    ),
    ImportFieldDefinition(
      key: 'status',
      header: 'Status',
      businessTypes: ['retail', 'restaurant'],
      required: false,
      defaultValue: 'Active',
      dataType: FieldDataType.string,
      description: 'Product active status: Active or Inactive',
    ),
    ImportFieldDefinition(
      key: 'imageUrls',
      header: 'Image URLs',
      businessTypes: ['retail', 'restaurant'],
      required: false,
      dataType: FieldDataType.imageList,
      description: 'Pipe-separated URLs (e.g. url1|url2)',
    ),

    // Retail Specific
    ImportFieldDefinition(
      key: 'barcode',
      header: 'Barcode',
      businessTypes: ['retail'],
      required: false,
      defaultValue: '',
      dataType: FieldDataType.string,
      description: 'UPC/EAN/Custom Barcode string',
    ),
    ImportFieldDefinition(
      key: 'sku',
      header: 'SKU',
      businessTypes: ['retail'],
      required: false,
      defaultValue: '',
      dataType: FieldDataType.string,
      description: 'Stock Keeping Unit identifier',
    ),
    ImportFieldDefinition(
      key: 'purchasePrice',
      header: 'Purchase Price',
      businessTypes: ['retail'],
      required: false,
      defaultValue: 0.0,
      dataType: FieldDataType.doubleType,
      description: 'Cost/purchase price from supplier',
    ),
    ImportFieldDefinition(
      key: 'stock',
      header: 'Stock',
      businessTypes: ['retail'],
      required: false,
      defaultValue: 0,
      dataType: FieldDataType.intType,
      description: 'Current in-hand stock quantity',
    ),
    ImportFieldDefinition(
      key: 'openingStock',
      header: 'Opening Stock',
      businessTypes: ['retail'],
      required: false,
      defaultValue: 0,
      dataType: FieldDataType.intType,
      description: 'Baseline historical opening stock',
    ),
    ImportFieldDefinition(
      key: 'supplier',
      header: 'Supplier',
      businessTypes: ['retail'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Supplier or vendor name',
    ),
    ImportFieldDefinition(
      key: 'warehouse',
      header: 'Warehouse',
      businessTypes: ['retail'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Warehouse location name',
    ),
    ImportFieldDefinition(
      key: 'shelf',
      header: 'Shelf',
      businessTypes: ['retail'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Shelf or aisle location',
    ),
    ImportFieldDefinition(
      key: 'unit',
      header: 'Unit',
      businessTypes: ['retail'],
      required: false,
      defaultValue: 'Pcs',
      dataType: FieldDataType.string,
      description: 'Unit of measure (Pcs, Kg, Ltr, Bottle)',
    ),
    ImportFieldDefinition(
      key: 'gst',
      header: 'GST %',
      businessTypes: ['retail', 'restaurant'],
      required: false,
      defaultValue: 0.0,
      dataType: FieldDataType.doubleType,
      description: 'Applicable GST percentage',
    ),
    ImportFieldDefinition(
      key: 'hsn',
      header: 'HSN Code',
      businessTypes: ['retail'],
      required: false,
      dataType: FieldDataType.string,
      description: 'HSN / SAC tax code',
    ),
    ImportFieldDefinition(
      key: 'brand',
      header: 'Brand',
      businessTypes: ['retail'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Brand or manufacturer name',
    ),

    // Restaurant Specific
    ImportFieldDefinition(
      key: 'isVeg',
      header: 'Is Veg',
      businessTypes: ['restaurant'],
      required: false,
      defaultValue: true,
      dataType: FieldDataType.boolType,
      description: 'Vegetarian indicator: True/Yes/Veg or False/No/Non Veg',
    ),
    ImportFieldDefinition(
      key: 'prepTime',
      header: 'Prep Time',
      businessTypes: ['restaurant'],
      required: false,
      defaultValue: 0,
      dataType: FieldDataType.intType,
      description: 'Preparation time in minutes',
    ),
    ImportFieldDefinition(
      key: 'availableAllDay',
      header: 'Available All Shifts',
      businessTypes: ['restaurant'],
      required: false,
      defaultValue: true,
      dataType: FieldDataType.boolType,
      description: 'All day availability toggle',
    ),
    ImportFieldDefinition(
      key: 'shiftNames',
      header: 'Shift Names',
      businessTypes: ['restaurant'],
      required: false,
      dataType: FieldDataType.string,
      description: 'Pipe/comma separated shift names (e.g. Breakfast|Lunch)',
    ),
    ImportFieldDefinition(
      key: 'displayOrder',
      header: 'Display Order',
      businessTypes: ['restaurant'],
      required: false,
      defaultValue: 0,
      dataType: FieldDataType.intType,
      description: 'Sort/display order index on menu',
    ),
    ImportFieldDefinition(
      key: 'attributes',
      header: 'Attributes',
      businessTypes: ['retail', 'restaurant'],
      required: false,
      dataType: FieldDataType.attributeMap,
      description: 'Key-value attributes (e.g. Color:Red|Size:XL)',
    ),
  ];

  static List<ImportFieldDefinition> getFieldsForMode(String mode) {
    final modeLower = mode.toLowerCase();
    return fields.where((f) => f.businessTypes.contains(modeLower)).toList();
  }

  static List<String> getHeadersForMode(String mode) {
    return getFieldsForMode(mode).map((f) => f.header).toList();
  }

  static ImportFieldDefinition? findByHeader(String headerName) {
    final cleanHeader = headerName.trim().toLowerCase();
    for (final field in fields) {
      if (field.header.toLowerCase() == cleanHeader ||
          field.key.toLowerCase() == cleanHeader) {
        return field;
      }
    }
    return null;
  }
}
