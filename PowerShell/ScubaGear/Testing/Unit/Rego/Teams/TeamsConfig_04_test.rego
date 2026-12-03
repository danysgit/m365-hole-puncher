package teams_test
import rego.v1
import data.teams
import data.utils.key.TestResult
import data.utils.report.CheckedSkippedDetails
import data.utils.key.FAIL
import data.utils.key.PASS


#
# Policy MS.TEAMS.4.1v1
#--
test_AllowEmailIntoChannel_Correct_V1 if {
    Output := teams.tests with input.client_configuration as [ClientConfiguration]

    TestResult("MS.TEAMS.4.1v1", Output, PASS, true) == true
}

test_AllowEmailIntoChannel_Correct_V1_multi if {
    Config := json.patch(ClientConfiguration, [{"op": "add", "path": "Identity", "value": "Tag:AllOn"}])

    Output := teams.tests with input.client_configuration as [ClientConfiguration, Config]

    TestResult("MS.TEAMS.4.1v1", Output, PASS, true) == true
}

test_AllowEmailIntoChannel_Incorrect if {
    Config := json.patch(ClientConfiguration, [{"op": "add", "path": "AllowEmailIntoChannel", "value": true}])

    Output := teams.tests with input.client_configuration as [Config]

    TestResult("MS.TEAMS.4.1v1", Output, FAIL, false) == true
}

test_AllowEmailIntoChannel_Incorrect_multi if {
    Config1 := json.patch(ClientConfiguration, [{"op": "add", "path": "AllowEmailIntoChannel", "value": true}])
    Config2 := json.patch(ClientConfiguration,
                    [{"op": "add", "path": "Identity", "value": "Tag:AllOn"},
                    {"op": "add", "path": "AllowEmailIntoChannel", "value": true}])

    Output := teams.tests with input.client_configuration as [Config1, Config2]

    TestResult("MS.TEAMS.4.1v1", Output, FAIL, false) == true
}

