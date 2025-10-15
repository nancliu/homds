"""
Unit tests for KPI matrix validation
Feature: 004-kpi
Task: T003b
Created: 2025-10-15

Tests the KPI applicability matrix validation logic to ensure:
1. Valid KPI-dimension combinations are accepted
2. Invalid combinations are rejected with appropriate errors
3. Matrix completeness (all dimensions have KPI definitions)

Constitution Principle III: Test-First (NON-NEGOTIABLE)
"""

import sys
from pathlib import Path

# Add project root to Python path
project_root = Path(__file__).parent.parent
sys.path.insert(0, str(project_root))

import pytest


def test_validate_kpi_dimension_valid_combinations():
    """Test all valid KPI-dimension pairs from KPI_DIMENSION_MATRIX"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test valid combinations for gantry dimension
    assert validate_kpi_dimension('speed_mean', 'gantry') == True
    assert validate_kpi_dimension('speed_std', 'gantry') == True
    assert validate_kpi_dimension('free_flow_speed', 'gantry') == True
    assert validate_kpi_dimension('flow_mean', 'gantry') == True
    assert validate_kpi_dimension('congestion_hours', 'gantry') == True

    # Test valid combinations for OD dimension
    assert validate_kpi_dimension('mtt_mean', 'od') == True
    assert validate_kpi_dimension('mtt_std', 'od') == True
    assert validate_kpi_dimension('tt50', 'od') == True
    assert validate_kpi_dimension('flow_mean', 'od') == True

    # Test valid combinations for tollsquare dimensions
    assert validate_kpi_dimension('flow_mean', 'tollsquare_on') == True
    assert validate_kpi_dimension('flow_p85', 'tollsquare_on') == True
    assert validate_kpi_dimension('flow_mean', 'tollsquare_off') == True
    assert validate_kpi_dimension('capacity_utilization', 'tollsquare_off') == True


def test_validate_kpi_dimension_invalid_combinations():
    """Test rejection of invalid KPI-dimension pairs"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test invalid combinations (speed KPIs not applicable to OD)
    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('speed_mean', 'od')

    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('free_flow_speed', 'od')

    # Test invalid combinations (time KPIs not applicable to gantry)
    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('mtt_mean', 'gantry')

    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('tt50', 'tollsquare_on')

    # Test invalid combinations (speed KPIs not applicable to tollsquare)
    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('speed_mean', 'tollsquare_on')

    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('congestion_hours', 'tollsquare_off')


def test_validate_kpi_dimension_invalid_kpi_name():
    """Test rejection of unknown KPI names"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test completely invalid KPI name
    with pytest.raises(ValueError):
        validate_kpi_dimension('invalid_kpi_name', 'gantry')

    with pytest.raises(ValueError):
        validate_kpi_dimension('nonexistent_metric', 'od')


def test_validate_kpi_dimension_invalid_dimension():
    """Test rejection of unknown dimension types"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test invalid dimension names
    with pytest.raises(ValueError):
        validate_kpi_dimension('flow_mean', 'invalid_dimension')

    with pytest.raises(ValueError):
        validate_kpi_dimension('speed_mean', 'unknown_type')


def test_kpi_matrix_completeness():
    """Verify all dimensions have KPI definitions"""
    from api.utils.kpi_matrix import KPI_DIMENSION_MATRIX

    # Verify all expected dimensions exist
    assert 'gantry' in KPI_DIMENSION_MATRIX
    assert 'tollsquare_on' in KPI_DIMENSION_MATRIX
    assert 'tollsquare_off' in KPI_DIMENSION_MATRIX
    assert 'od' in KPI_DIMENSION_MATRIX

    # Verify each dimension has at least one KPI
    assert len(KPI_DIMENSION_MATRIX['gantry']) > 0
    assert len(KPI_DIMENSION_MATRIX['tollsquare_on']) > 0
    assert len(KPI_DIMENSION_MATRIX['tollsquare_off']) > 0
    assert len(KPI_DIMENSION_MATRIX['od']) > 0

    # Verify gantry has speed KPIs (dimension-specific validation)
    assert 'speed_mean' in KPI_DIMENSION_MATRIX['gantry']
    assert 'free_flow_speed' in KPI_DIMENSION_MATRIX['gantry']

    # Verify OD has time KPIs (dimension-specific validation)
    assert 'mtt_mean' in KPI_DIMENSION_MATRIX['od']
    assert 'tt50' in KPI_DIMENSION_MATRIX['od']

    # Verify all dimensions have flow KPIs (common across dimensions)
    assert 'flow_mean' in KPI_DIMENSION_MATRIX['gantry']
    assert 'flow_mean' in KPI_DIMENSION_MATRIX['tollsquare_on']
    assert 'flow_mean' in KPI_DIMENSION_MATRIX['tollsquare_off']
    assert 'flow_mean' in KPI_DIMENSION_MATRIX['od']


def test_kpi_matrix_structure():
    """Verify KPI_DIMENSION_MATRIX has correct structure"""
    from api.utils.kpi_matrix import KPI_DIMENSION_MATRIX

    # Verify it's a dictionary
    assert isinstance(KPI_DIMENSION_MATRIX, dict)

    # Verify all dimension values are lists
    for dimension, kpis in KPI_DIMENSION_MATRIX.items():
        assert isinstance(kpis, list), f"Dimension {dimension} should have list of KPIs"

        # Verify all KPI names are strings
        for kpi in kpis:
            assert isinstance(kpi, str), f"KPI name should be string, got {type(kpi)}"
            assert len(kpi) > 0, "KPI name should not be empty"


def test_validate_kpi_dimension_none_values():
    """Test handling of None values"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test None kpi_name
    with pytest.raises((ValueError, TypeError)):
        validate_kpi_dimension(None, 'gantry')

    # Test None dimension
    with pytest.raises((ValueError, TypeError)):
        validate_kpi_dimension('flow_mean', None)

    # Test both None
    with pytest.raises((ValueError, TypeError)):
        validate_kpi_dimension(None, None)


def test_validate_kpi_dimension_case_sensitivity():
    """Test case sensitivity of KPI and dimension names"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test lowercase KPI names (should fail if case-sensitive)
    with pytest.raises(ValueError):
        validate_kpi_dimension('SPEED_MEAN', 'gantry')

    with pytest.raises(ValueError):
        validate_kpi_dimension('Speed_Mean', 'gantry')

    # Test uppercase dimension (should fail if case-sensitive)
    with pytest.raises(ValueError):
        validate_kpi_dimension('speed_mean', 'GANTRY')

    with pytest.raises(ValueError):
        validate_kpi_dimension('speed_mean', 'Gantry')
