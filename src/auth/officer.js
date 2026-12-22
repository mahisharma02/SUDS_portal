// Authorization comes from server-managed app metadata, not user-editable metadata.
export const isOfficer = user => user?.app_metadata?.role === 'officer'
