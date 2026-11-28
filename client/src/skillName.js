const skillNames = { css: 'CSS', html: 'HTML', sql: 'SQL', javascript: 'JavaScript', react: 'React' }
export const skillName = slug => skillNames[slug] || (slug[0].toUpperCase() + slug.slice(1)).replaceAll('-', ' ')
