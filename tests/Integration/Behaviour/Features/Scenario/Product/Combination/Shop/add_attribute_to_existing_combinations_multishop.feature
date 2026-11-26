# ./vendor/bin/behat -c tests/Integration/Behaviour/behat.yml -s product --tags add-attribute-to-existing-combinations-multishop
@restore-products-before-feature
@clear-cache-before-feature
@restore-shops-after-feature
@clear-cache-after-feature
@product-combination
@product-multishop
@add-attribute-to-existing-combinations-multishop
Feature: Add an attribute to the existing combinations of a product when using multi-shop feature
  As a BO user
  I need the added attribute to be available in every shop of the combinations it is added to

  Background:
    Given language with iso code "en" is the default one
    And attribute group "Size" named "Size" in en language exists
    And attribute group "Color" named "Color" in en language exists
    And attribute group "Dimension" named "Dimension" in en language exists
    And attribute "S" named "S" in en language exists
    And attribute "M" named "M" in en language exists
    And attribute "Red" named "Red" in en language exists
    And attribute "40x60cm" named "40x60cm" in en language exists
    And shop "shop1" with name "test_shop" exists
    And I enable multishop feature
    And I add a shop group "test_second_shop_group" with name "Test second shop group" and color "green"
    And I add a shop "shop2" with name "test_second_shop" and color "blue" for the group "test_second_shop_group"
    And I add a shop "shop3" with name "test_third_shop" and color "blue" for the group "test_second_shop_group"
    And single shop context is loaded

  Scenario: The attribute must be available in every shop of the combinations
    Given I add product "product1" to shop "shop2" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I associate attribute group "Size" with shops "shop2,shop3"
    And I associate attribute "S" with shops "shop2,shop3"
    And I associate attribute "M" with shops "shop2,shop3"
    And I set following shops for product "product1":
      | source shop | shop2       |
      | shops       | shop2,shop3 |
    And I generate combinations for product "product1" in all shops using following attributes:
      | Size | [S,M] |
    And product "product1" should have the following combinations for shops "shop2,shop3":
      | id reference | combination name | reference | attributes | impact on price | quantity | is default |
      | product1S    | Size - S         |           | [Size:S]   | 0               | 0        | true       |
      | product1M    | Size - M         |           | [Size:M]   | 0               | 0        | false      |
    And I associate attribute group "Color" with shops "shop2,shop3"
    And I associate attribute "Red" with shops "shop2"
    But attribute "Red" is not associated to shops "shop3"
    When I add attribute "Red" to existing combinations of product product1
    Then I should get error that the attribute is not available in every shop of the existing combinations
    And product "product1" should have the following combinations for shops "shop2,shop3":
      | id reference | combination id | combination name | reference | attributes | impact on price | quantity | is default |
      |              | product1S      | Size - S         |           | [Size:S]   | 0               | 0        | true       |
      |              | product1M      | Size - M         |           | [Size:M]   | 0               | 0        | false      |
    When I associate attribute "Red" with shops "shop2,shop3"
    And I add attribute "Red" to existing combinations of product product1
    Then product "product1" should have the following combinations for shops "shop2,shop3":
      | id reference | combination id | combination name      | reference | attributes         | impact on price | quantity | is default |
      |              | product1S      | Size - S, Color - Red |           | [Size:S,Color:Red] | 0               | 0        | true       |
      |              | product1M      | Size - M, Color - Red |           | [Size:M,Color:Red] | 0               | 0        | false      |

  Scenario: The attribute group must be available in every shop of the combinations
    Given I add product "product2" to shop "shop2" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I associate attribute group "Size" with shops "shop2,shop3"
    And I associate attribute "S" with shops "shop2,shop3"
    And I set following shops for product "product2":
      | source shop | shop2       |
      | shops       | shop2,shop3 |
    And I generate combinations for product "product2" in all shops using following attributes:
      | Size | [S] |
    And product "product2" should have the following combinations for shops "shop2,shop3":
      | id reference | combination name | reference | attributes | impact on price | quantity | is default |
      | product2S    | Size - S         |           | [Size:S]   | 0               | 0        | true       |
    And I associate attribute group "Dimension" with shops "shop2"
    And I associate attribute "40x60cm" with shops "shop2,shop3"
    But attribute group "Dimension" is not associated to shops "shop3"
    When I add attribute "40x60cm" to existing combinations of product product2
    Then I should get error that the attribute is not available in every shop of the existing combinations
    And product "product2" should have the following combinations for shops "shop2,shop3":
      | id reference | combination id | combination name | reference | attributes | impact on price | quantity | is default |
      |              | product2S      | Size - S         |           | [Size:S]   | 0               | 0        | true       |

  Scenario: The combinations to update can belong to different shops
    Given I add product "product3" to shop "shop2" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I associate attribute group "Size" with shops "shop2,shop3"
    And I associate attribute group "Color" with shops "shop2,shop3"
    And I associate attribute "S" with shops "shop2,shop3"
    And I associate attribute "M" with shops "shop2,shop3"
    And I associate attribute "Red" with shops "shop2,shop3"
    And I set following shops for product "product3":
      | source shop | shop2       |
      | shops       | shop2,shop3 |
    # The first combination belongs to the last shop, so the shops of the combinations are not listed in ascending order
    And I generate combinations in shop "shop3" for product product3 using following attributes:
      | Size | [S] |
    And I generate combinations in shop "shop2" for product product3 using following attributes:
      | Size | [M] |
    And product "product3" should have the following combinations for shops "shop3":
      | id reference | combination name | reference | attributes | impact on price | quantity | is default |
      | product3S    | Size - S         |           | [Size:S]   | 0               | 0        | true       |
    And product "product3" should have the following combinations for shops "shop2":
      | id reference | combination name | reference | attributes | impact on price | quantity | is default |
      | product3M    | Size - M         |           | [Size:M]   | 0               | 0        | true       |
    When I add attribute "Red" to existing combinations of product product3
    Then product "product3" should have the following combinations for shops "shop3":
      | id reference | combination id | combination name      | reference | attributes         | impact on price | quantity | is default |
      |              | product3S      | Size - S, Color - Red |           | [Size:S,Color:Red] | 0               | 0        | true       |
    And product "product3" should have the following combinations for shops "shop2":
      | id reference | combination id | combination name      | reference | attributes         | impact on price | quantity | is default |
      |              | product3M      | Size - M, Color - Red |           | [Size:M,Color:Red] | 0               | 0        | true       |
