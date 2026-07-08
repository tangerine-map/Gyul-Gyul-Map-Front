import { NaverMapView } from '@mj-studio/react-native-naver-map';
import { Platform, StyleSheet, View } from 'react-native';

import { MapTopPanel } from '@/components/map-top-panel';
import { ThemedText } from '@/components/themed-text';

const INITIAL_CAMERA = {
  latitude: 37.5665,
  longitude: 126.978,
  zoom: 14,
};

export default function MapScreen() {
  if (Platform.OS === 'web') {
    return (
      <View style={styles.container}>
        <MapTopPanel />
        <View style={styles.fallback}>
          <ThemedText type="subtitle">네이버 지도는 iOS/Android 앱에서만 지원됩니다.</ThemedText>
        </View>
      </View>
    );
  }

  return (
    <View style={styles.container}>
      <MapTopPanel />
      <NaverMapView style={styles.map} initialCamera={INITIAL_CAMERA} mapType="Basic" />
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  map: {
    flex: 1,
  },
  fallback: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    paddingHorizontal: 24,
  },
});
