"""
Integration test for baseline_service with real database
Tests the KPI Baseline Correction System with actual data
"""

import sys
sys.path.insert(0, 'd:/projects/homds')

from api.services.baseline_service import fetch_baseline_stats
from api.database import get_db

def test_gantry_flow_baseline():
    """Test 1: Gantry flow_mean with historical data"""
    print("\n" + "="*80)
    print("TEST 1: Gantry flow_mean baseline (should have historical data)")
    print("="*80)

    result = fetch_baseline_stats(
        entity_id='G000551002000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='flow_mean'
    )

    print(f"Entity: G000551002000110010 (gantry, workday, flow_mean)")
    print(f"  baseline_mean: {result.get('baseline_mean')}")
    print(f"  baseline_std: {result.get('baseline_std')}")
    print(f"  batch_count: {result.get('batch_count')}")
    print(f"  data_available: {result.get('data_available')}")
    print(f"  baseline_type: {result.get('baseline_type')}")
    print(f"  is_temporary_baseline: {result.get('is_temporary_baseline')}")

    # Assertions
    assert result['baseline_mean'] is not None, "❌ baseline_mean should not be None"
    assert result['baseline_mean'] > 0, "❌ baseline_mean should be > 0"
    assert result['data_available'] is True, "❌ data_available should be True"
    assert result['baseline_type'] == 'historical_mean', "❌ baseline_type should be historical_mean"
    print("✅ PASS: Returns valid historical baseline")


def test_ideal_value_baseline():
    """Test 2: capacity_utilization should return 85% ideal value"""
    print("\n" + "="*80)
    print("TEST 2: Capacity utilization (should return 85% ideal value)")
    print("="*80)

    result = fetch_baseline_stats(
        entity_id='G000551002000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='capacity_utilization'
    )

    print(f"Entity: G000551002000110010 (gantry, workday, capacity_utilization)")
    print(f"  baseline_mean: {result.get('baseline_mean')}")
    print(f"  baseline_type: {result.get('baseline_type')}")
    print(f"  message: {result.get('message')}")
    print(f"  data_available: {result.get('data_available')}")

    # Assertions
    assert result['baseline_mean'] == 85.0, f"❌ baseline_mean should be 85.0, got {result['baseline_mean']}"
    assert result['baseline_type'] == 'ideal_value', "❌ baseline_type should be ideal_value"
    assert result['data_available'] is True, "❌ data_available should be True"
    print("✅ PASS: Returns 85% ideal value baseline")


def test_invalid_kpi_dimension():
    """Test 3: mtt_mean on gantry should be invalid"""
    print("\n" + "="*80)
    print("TEST 3: Invalid KPI-dimension combination (mtt_mean on gantry)")
    print("="*80)

    result = fetch_baseline_stats(
        entity_id='G000551002000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='mtt_mean'
    )

    print(f"Entity: G000551002000110010 (gantry, workday, mtt_mean - INVALID)")
    print(f"  baseline_mean: {result.get('baseline_mean')}")
    print(f"  data_available: {result.get('data_available')}")
    print(f"  baseline_type: {result.get('baseline_type')}")
    print(f"  reason: {result.get('reason')}")
    print(f"  message: {result.get('message')}")

    # Assertions
    assert result['baseline_mean'] is None, "❌ baseline_mean should be None for invalid combo"
    assert result['data_available'] is False, "❌ data_available should be False"
    assert result['baseline_type'] == 'invalid', "❌ baseline_type should be invalid"
    assert result['reason'] == 'incompatible_dimension', "❌ reason should be incompatible_dimension"
    print("✅ PASS: Correctly rejects invalid KPI-dimension combination")


def test_no_baseline_kpi():
    """Test 4: distance_km should return no_baseline"""
    print("\n" + "="*80)
    print("TEST 4: No baseline KPI (distance_km)")
    print("="*80)

    result = fetch_baseline_stats(
        entity_id='OD_SOME_PAIR',
        dimension='od',
        pattern_type='workday',
        kpi_name='distance_km'
    )

    print(f"Entity: OD_SOME_PAIR (od, workday, distance_km)")
    print(f"  baseline_mean: {result.get('baseline_mean')}")
    print(f"  data_available: {result.get('data_available')}")
    print(f"  baseline_type: {result.get('baseline_type')}")
    print(f"  reason: {result.get('reason')}")

    # Assertions
    assert result['baseline_mean'] is None, "❌ baseline_mean should be None"
    assert result['data_available'] is False, "❌ data_available should be False"
    assert result['baseline_type'] == 'no_baseline', "❌ baseline_type should be no_baseline"
    assert result['reason'] == 'not_applicable', "❌ reason should be not_applicable"
    print("✅ PASS: Correctly returns no_baseline for distance_km")


def test_od_mtt_baseline():
    """Test 5: OD mtt_mean should have historical data"""
    print("\n" + "="*80)
    print("TEST 5: OD mtt_mean baseline (should have historical data)")
    print("="*80)

    # First, find an OD pair with data
    from api.database import get_db
    db = get_db()
    query = """
        SELECT entity_id
        FROM highway.historical_baseline
        WHERE dimension = 'od'
          AND pattern_type = 'workday'
          AND mtt_baseline_mean IS NOT NULL
        LIMIT 1
    """
    result_db = db.execute_query(query)

    if not result_db:
        print("⚠️  SKIP: No OD entities with mtt_baseline_mean found")
        return

    od_entity = result_db[0]['entity_id']
    print(f"Testing with OD entity: {od_entity}")

    result = fetch_baseline_stats(
        entity_id=od_entity,
        dimension='od',
        pattern_type='workday',
        kpi_name='mtt_mean'
    )

    print(f"Entity: {od_entity} (od, workday, mtt_mean)")
    print(f"  baseline_mean: {result.get('baseline_mean')}")
    print(f"  baseline_std: {result.get('baseline_std')}")
    print(f"  batch_count: {result.get('batch_count')}")
    print(f"  data_available: {result.get('data_available')}")
    print(f"  baseline_type: {result.get('baseline_type')}")

    # Assertions
    assert result['baseline_mean'] is not None, "❌ baseline_mean should not be None"
    assert result['baseline_mean'] > 0, "❌ baseline_mean should be > 0"
    assert result['data_available'] is True, "❌ data_available should be True"
    assert result['baseline_type'] == 'historical_mean', "❌ baseline_type should be historical_mean"
    print("✅ PASS: Returns valid OD mtt_mean baseline")


if __name__ == '__main__':
    print("\n" + "="*80)
    print("KPI BASELINE CORRECTION SYSTEM - INTEGRATION TESTS")
    print("Testing with real database: highway.historical_baseline")
    print("="*80)

    tests = [
        ("Historical baseline (gantry flow_mean)", test_gantry_flow_baseline),
        ("Ideal value baseline (capacity_utilization)", test_ideal_value_baseline),
        ("Invalid KPI-dimension validation", test_invalid_kpi_dimension),
        ("No baseline strategy (distance_km)", test_no_baseline_kpi),
        ("OD mtt_mean baseline", test_od_mtt_baseline),
    ]

    passed = 0
    failed = 0

    for test_name, test_func in tests:
        try:
            test_func()
            passed += 1
        except AssertionError as e:
            print(f"❌ FAILED: {e}")
            failed += 1
        except Exception as e:
            print(f"❌ ERROR: {e}")
            import traceback
            traceback.print_exc()
            failed += 1

    print("\n" + "="*80)
    print(f"INTEGRATION TEST RESULTS: {passed} passed, {failed} failed")
    print("="*80)

    if failed == 0:
        print("✅ ALL INTEGRATION TESTS PASSED!")
    else:
        print(f"❌ {failed} test(s) failed")
        sys.exit(1)
