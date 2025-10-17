"""
Test Suite: Batch KPI Calculation - Speed Percentile Tests
Feature: Speed Percentile KPI Enhancement (v0.8.1)
Purpose: Validate SQL function calculate_batch_kpi correctly computes speed_p50 and speed_p85

Test-First Approach (TDD):
- T007: test_speed_percentile_calculation_accuracy
- T008: test_speed_percentile_null_on_low_coverage
- T009: test_speed_percentile_null_for_od_dimension

These tests MUST FAIL before implementation (T011) to ensure TDD compliance.
"""

import pytest
import psycopg2
from psycopg2.extras import RealDictCursor
import os
from dotenv import load_dotenv

load_dotenv()

@pytest.fixture(scope="module")
def db_connection():
    """Create database connection for testing"""
    conn = psycopg2.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=os.getenv("DB_PORT", "5432"),
        database=os.getenv("DB_NAME", "homds"),
        user=os.getenv("DB_USER", "postgres"),
        password=os.getenv("DB_PASSWORD")
    )
    yield conn
    conn.close()


def test_speed_percentile_calculation_accuracy(db_connection):
    """
    T007: Verify speed_p50/p85 match manual calculations on known dataset

    Test Strategy:
    1. Insert test data with 24 hourly speed observations for gantry G000551002000110010
    2. Run calculate_batch_kpi('test_batch_t007', 'gantry')
    3. Compare calculated speed_p50/p85 to expected values (within 0.1 km/h tolerance)

    Expected: FAIL before T011 implementation (speed_p50/p85 columns not yet populated by function)
    """
    cursor = db_connection.cursor(cursor_factory=RealDictCursor)

    try:
        # Arrange: Insert test data with known percentile values
        # Speed values: 60, 65, 70, 75, 80, 85, 90, 95, 100, 105, 110, 115 (repeated twice for 24 hours)
        # Expected P50 (median) = 87.5 km/h (average of 12th and 13th values: 85 and 90)
        # Expected P85 = 106.25 km/h (85% of 24 = 20.4, interpolate between 20th and 21st: 105 and 110)

        cursor.execute("""
            -- Clean up any existing test data
            DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t007';
            DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t007';

            -- Insert 24 hourly observations with known speed pattern
            INSERT INTO baseline.baseflow_pattern_gantry (
                batch_id, gantry_id, pattern_type, hour_of_day, avg_speed, flow_p50
            )
            SELECT
                'test_batch_t007',
                'G000551002000110010',
                'workday',
                hour_of_day,
                speed_val,
                100.0 -- dummy flow value
            FROM (VALUES
                (0, 60.0), (1, 65.0), (2, 70.0), (3, 75.0), (4, 80.0), (5, 85.0),
                (6, 90.0), (7, 95.0), (8, 100.0), (9, 105.0), (10, 110.0), (11, 115.0),
                (12, 60.0), (13, 65.0), (14, 70.0), (15, 75.0), (16, 80.0), (17, 85.0),
                (18, 90.0), (19, 95.0), (20, 100.0), (21, 105.0), (22, 110.0), (23, 115.0)
            ) AS test_data(hour_of_day, speed_val);
        """)
        db_connection.commit()

        # Act: Run batch KPI calculation function
        cursor.execute("SELECT highway.calculate_batch_kpi('test_batch_t007', 'gantry');")
        db_connection.commit()

        # Assert: Verify calculated percentiles match expected values
        cursor.execute("""
            SELECT speed_p50, speed_p85, data_completeness
            FROM highway.batch_kpi_summary
            WHERE batch_id = 'test_batch_t007'
              AND dimension = 'gantry'
              AND entity_id = 'G000551002000110010'
              AND pattern_type = 'workday';
        """)
        result = cursor.fetchone()

        assert result is not None, "No KPI record found for test batch"
        assert result['data_completeness'] == 100.0, f"Expected 100% coverage, got {result['data_completeness']}%"

        # P50 (median) = 87.5 km/h (average of 85 and 90)
        expected_p50 = 87.5
        actual_p50 = float(result['speed_p50']) if result['speed_p50'] is not None else None
        assert actual_p50 is not None, "speed_p50 is NULL but should have value"
        assert abs(actual_p50 - expected_p50) <= 0.1, \
            f"P50 mismatch: expected {expected_p50}, got {actual_p50}, diff={abs(actual_p50 - expected_p50)}"

        # P85 = 106.25 km/h (interpolation between 105 and 110)
        expected_p85 = 106.25
        actual_p85 = float(result['speed_p85']) if result['speed_p85'] is not None else None
        assert actual_p85 is not None, "speed_p85 is NULL but should have value"
        assert abs(actual_p85 - expected_p85) <= 0.1, \
            f"P85 mismatch: expected {expected_p85}, got {actual_p85}, diff={abs(actual_p85 - expected_p85)}"

    finally:
        # Cleanup: Remove test data
        cursor.execute("""
            DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t007';
            DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t007';
        """)
        db_connection.commit()


def test_speed_percentile_null_on_low_coverage(db_connection):
    """
    T008: Verify NULL returned when coverage < 50%

    Test Strategy:
    1. Insert test data with only 10 of 24 hours having speed data (41.7% coverage)
    2. Run calculate_batch_kpi('test_batch_t008', 'gantry')
    3. Verify speed_p50 IS NULL AND speed_p85 IS NULL

    Expected: FAIL before T011 implementation (function doesn't enforce 50% threshold yet)
    """
    cursor = db_connection.cursor(cursor_factory=RealDictCursor)

    try:
        # Arrange: Insert sparse test data (10 of 24 hours = 41.7% coverage)
        cursor.execute("""
            DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t008';
            DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t008';

            INSERT INTO baseline.baseflow_pattern_gantry (
                batch_id, gantry_id, pattern_type, hour_of_day, avg_speed, flow_p50
            )
            SELECT
                'test_batch_t008',
                'G000551002000110010',
                'workday',
                hour_of_day,
                speed_val,
                100.0
            FROM (VALUES
                (0, 80.0), (1, 85.0), (2, 90.0), (3, 95.0), (4, 100.0),
                (5, 105.0), (6, 110.0), (7, 115.0), (8, 120.0), (9, 125.0)
            ) AS test_data(hour_of_day, speed_val);
        """)
        db_connection.commit()

        # Act: Run batch KPI calculation
        cursor.execute("SELECT highway.calculate_batch_kpi('test_batch_t008', 'gantry');")
        db_connection.commit()

        # Assert: Verify NULL values due to low coverage
        cursor.execute("""
            SELECT speed_p50, speed_p85, data_completeness
            FROM highway.batch_kpi_summary
            WHERE batch_id = 'test_batch_t008'
              AND dimension = 'gantry'
              AND entity_id = 'G000551002000110010'
              AND pattern_type = 'workday';
        """)
        result = cursor.fetchone()

        assert result is not None, "No KPI record found for test batch"
        assert result['data_completeness'] < 50.0, \
            f"Expected coverage < 50%, got {result['data_completeness']}%"

        assert result['speed_p50'] is None, \
            f"speed_p50 should be NULL for coverage={result['data_completeness']}%, got {result['speed_p50']}"
        assert result['speed_p85'] is None, \
            f"speed_p85 should be NULL for coverage={result['data_completeness']}%, got {result['speed_p85']}"

    finally:
        cursor.execute("""
            DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t008';
            DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t008';
        """)
        db_connection.commit()


def test_speed_percentile_null_for_od_dimension(db_connection):
    """
    T009: Verify NULL for non-gantry dimensions

    Test Strategy:
    1. Run calculate_batch_kpi('test_batch_t009', 'od')
    2. Verify speed_p50 IS NULL for all OD records

    Expected: FAIL before T011 implementation (function doesn't set NULL for non-gantry yet)
    """
    cursor = db_connection.cursor(cursor_factory=RealDictCursor)

    try:
        # Arrange: OD dimension doesn't have speed data (existing pattern)
        cursor.execute("""
            DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t009' AND dimension = 'od';

            -- Create a minimal OD test record (if OD data exists in baseline)
            -- Note: This test may need adjustment based on actual OD data availability
        """)
        db_connection.commit()

        # Act: Run batch KPI calculation for OD dimension
        # Note: May fail if no OD data exists - that's expected
        try:
            cursor.execute("SELECT highway.calculate_batch_kpi('test_batch_t009', 'od');")
            db_connection.commit()

            # Assert: Verify speed_p50 and speed_p85 are NULL for OD dimension
            cursor.execute("""
                SELECT speed_p50, speed_p85, entity_id
                FROM highway.batch_kpi_summary
                WHERE batch_id = 'test_batch_t009'
                  AND dimension = 'od'
                LIMIT 1;
            """)
            result = cursor.fetchone()

            if result is not None:
                assert result['speed_p50'] is None, \
                    f"speed_p50 should be NULL for OD dimension, got {result['speed_p50']}"
                assert result['speed_p85'] is None, \
                    f"speed_p85 should be NULL for OD dimension, got {result['speed_p85']}"
            else:
                pytest.skip("No OD data available for test batch - test skipped")

        except psycopg2.Error as e:
            if "no OD data" in str(e):
                pytest.skip("No OD data available - test skipped")
            else:
                raise

    finally:
        cursor.execute("DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t009';")
        db_connection.commit()


if __name__ == "__main__":
    # Run tests with pytest
    pytest.main([__file__, "-v", "--tb=short"])
