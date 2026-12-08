// Brand colours shared by the module pages (same values as dashboard.html).
// Load right after the Tailwind CDN script.
tailwind.config = {
  theme: {
    extend: {
      colors: {
        brand: {
          sidebar: '#0f172a',
          sidebarHover: '#1e293b',
          activePill: '#1d4ed8',
          contentBg: '#fefcf6',
          bannerBg: '#1e3a8a',
          cardBg: '#fffdfa',
          cardBorder: '#f3eedf',
          textMain: '#1e293b',
          badgeUserBg: '#dcfce7',
          badgeUserText: '#15803d',
          badgeAdminBg: '#fef3c7',
          badgeAdminText: '#b45309'
        }
      },
      fontFamily: {
        sans: ['Inter', 'system-ui', 'sans-serif']
      }
    }
  }
};
