import type { ConfigContext } from 'expo/config';

const naverMapClientId = process.env.NAVER_MAP_CLIENT_ID ?? '';

export default ({ config }: ConfigContext) => ({
  ...config,
  plugins: [
    ...(config.plugins ?? []),
    [
      '@mj-studio/react-native-naver-map',
      {
        client_id: naverMapClientId,
        android: {
          ACCESS_FINE_LOCATION: true,
          ACCESS_COARSE_LOCATION: true,
        },
        ios: {
          NSLocationWhenInUseUsageDescription:
            '지도에서 현재 위치를 표시하기 위해 위치 정보가 필요합니다.',
        },
      },
    ],
    [
      'expo-build-properties',
      {
        android: {
          extraMavenRepos: ['https://repository.map.naver.com/archive/maven'],
        },
      },
    ],
  ],
});
