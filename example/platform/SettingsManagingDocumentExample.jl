using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.SettingsManagingModule: SettingsDocument
using ProjecturedPlatform.SettingsModule: Settings

# A string inside the settings of an editor that holds no group.
make_settings_document_document_example() = SettingsDocument(Settings(), PrimitiveString("content"))
