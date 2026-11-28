import Select from 'react-select'

export default function RecipientPicker({ options, selected, onSelect, disabled }) {
  return <div className="directory-select recipient-field">
    <Select aria-label="Recipient" classNamePrefix="directory-select" options={options}
      value={selected} isDisabled={disabled || !options.length} isClearable
      placeholder="Search by name or email…" noOptionsMessage={() => 'No matching recipients'}
      getOptionValue={row => row.email}
      getOptionLabel={row => [row.name, row.email].filter(Boolean).join(' · ')}
      formatOptionLabel={row => <span className="recipient-option">
        {row.name && row.name !== row.email && <strong>{row.name}</strong>}
        <span>{row.email}</span>
      </span>}
      onChange={onSelect}
      onInputChange={(text, change) => {
        if (change.action === 'input-change' && text && selected) onSelect(null)
      }}
    />
    {!options.length && <p className="detail">No recipients have an email address yet. Assign an email in Students or Coaches first.</p>}
  </div>
}
