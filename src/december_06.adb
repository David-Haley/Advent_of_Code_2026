with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings.Maps; use Ada.Strings.Maps;
with Ada.Strings.Maps.Constants; use Ada.Strings.Maps.Constants;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Ordered_Maps;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_06 is

   subtype Light_Ids is Positive;

   package Light_Lists is new Ada.Containers.Ordered_Sets (Light_Ids);
   use Light_Lists;

   package Light_Stores is new
     Ada.Containers.Ordered_Maps (Light_Ids, Light_Lists.Set);
   use Light_Stores;

   subtype Ordinates is Positive;
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   package Grids is new Ada.Containers.Ordered_Maps (Coordinates, Light_Ids);
   use Grids;

   subtype Fixed_Indices is Light_Ids range 1 .. 3;
   type Fixed_Lights is array (Fixed_Indices) of Coordinates;

   procedure Read_Input (Light_Store : out Light_Stores.Map;
                         Fixed_Light : out Fixed_Lights;
                         To_Find : out Light_Ids) is

      Input_File : File_Type;
      Text : Unbounded_String;
      Start_At, First : Positive;
      Last : Natural;
      Light_Id : Light_Ids;
      Light_List : Light_Lists.Set;

   begin -- Read_Input
      Clear (Light_Store);
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_06.txt");
         Fixed_Light := [(47, 30), (29, 59), (56, 35)];
         To_Find := 2026; -- From part two problem definition
      else
         Open (Input_File, In_File, Argument (1));
         Fixed_Light := [(11, 20), (10, 22), (12, 20)];
         To_Find := 7; -- From part two problem definition
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         Clear (Light_List);
         Start_At := 1;
         Find_Token (Text, Decimal_Digit_Set, Start_At, Inside, First, Last);
         Light_Id := Light_Ids'Value (Slice (Text, First, Last));
         while Last /= 0 loop
            Start_At := Last + 1;
            Find_Token (Text, Decimal_Digit_Set, Start_At, Inside, First,
                        Last);
            if Last /= 0 then
               Include (Light_List,
                       Light_Ids'Value (Slice (Text, First, Last)));
            end if; -- Last /= 0
         end loop; -- Last /= 0
         Insert (Light_Store, Light_Id, Light_List);
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   procedure Complete (Light_Store : in out Light_Stores.Map) is

      --  Not all the reciprical conections are in the map as read in. The
      --  missing connections are added. In example data Light Id 4 was
      --  missing, not just an incomplete list!

      Missing_Ids : Light_Lists.Set := Light_Lists.Empty_Set;

   begin -- Complete
      for Id in Iterate (Light_Store) loop
         for L of Element (Id) loop
            if not Contains (Light_Store, L) then
               Include (Missing_Ids, L);
            end if; -- not Contains (Light_Store, L)
         end loop; -- L of Element (Id)
      end loop; -- Id in Iterate (Light_Store)
      for L of Missing_Ids loop
         Insert (Light_Store, L, Light_Lists.Empty_Set);
      end loop; -- L of Missing_Ids
      for Id in Iterate (Light_Store) loop
         for L of Element (Id) loop
            --  Conected lights
            if not Contains (Light_Store (L), Key (Id)) then
               Include (Light_Store (L), Key (Id));
            end if; -- not Contains (Light_Store (L), Key (Id))
         end loop; -- L of Element (Id)
      end loop; -- Id in Iterate (Light_Store)
      --  Valid numbers of connections should be in the range 2 .. 4, where 2
      --  is a corner, 3 is an edge and 4 is in the interior light.
      for L of Light_Store loop
         if Length (L) < 2 or else Length (L) > 4 then
            raise Data_Error with "Too Invalid connection list :" & L'Img;
         end if; -- Length (L) < 2 or else Length (L) > 4
      end loop; -- L of Light_Store
   end Complete;

   procedure Build (Light_Store : in Light_Stores.Map;
                    Grid : out Grids.Map) is

      --  Assumes the lights form a complete rectangular grid of at least
      --  3 x 3, so that only corners have 2 connections and only edges 3.

      Placed : Light_Lists.Set := Light_Lists.Empty_Set;

      procedure Place (X, Y : in Ordinates; Light_Id : in Light_Ids) is

      begin -- Place
         Insert (Grid, (X, Y), Light_Id);
         Insert (Placed, Light_Id);
      end Place;

      function Unplaced (Light_Id : in Light_Ids) return Light_Lists.Set is
        (Element (Light_Store, Light_Id) - Placed);

      function Connections (Light_Id : in Light_Ids) return Count_Type is
        (Length (Element (Light_Store, Light_Id)));

      X, Y, Width : Ordinates := 1;
      L : Light_Stores.Cursor := First (Light_Store);
      N : Light_Lists.Cursor;
      Neighbours, Below : Light_Lists.Set;

   begin -- Build
      Clear (Grid);
      --  Find a corner, will have the lowest Id with only two connections.
      while Length (Element (L)) /= 2 loop
         Next (L);
      end loop; -- Length (Element (L)) /= 2
      Place (X, Y, Key (L));
      --  Top row, the next light is the lowest unplaced neighbour on the edge
      --  (fewer than 4 connections). Ends at the next corner.
      loop -- on X
         Neighbours := Unplaced (Grid ((X, Y)));
         N := First (Neighbours);
         while Connections (Element (N)) = 4 loop
            Next (N);
         end loop; -- Connections (Element (N)) = 4
         X := @ + 1;
         Place (X, Y, Element (N));
         exit when Connections (Element (N)) = 2;
      end loop; -- on X
      Width := X;
      --  Subsequent rows, once the row above is complete, the light below
      --  any light is its only unplaced neighbour.
      while not Is_Empty (Unplaced (Grid ((1, Y)))) loop
         Y := @ + 1;
         for X in Ordinates range 1 .. Width loop
            Below := Unplaced (Grid ((X, Y - 1)));
            if Length (Below) /= 1 then
               raise Data_Error with "Not a rectangular grid at" & X'Img &
                 "," & Y'Img;
            end if; -- Length (Below) /= 1
            Place (X, Y, First_Element (Below));
         end loop; -- X in Ordinates range 1 .. Width
      end loop; -- not Is_Empty (Unplaced (Grid ((1, Y))))
      if Length (Grid) /= Length (Light_Store) then
         raise Data_Error with "Placed" & Length (Grid)'Img & " of" &
           Length (Light_Store)'Img & " lights";
      end if; -- Length (Grid) /= Length (Light_Store)
   end Build;

   function Find_Center (Grid : in Grids.Map) return Light_Ids is

      Center : Coordinates := Last_Key (Grid);

   begin -- Find_Center
      Center.X := (Center.X + 1) / 2;
      Center.Y := (Center.Y + 1) / 2;
      return Grid (Center);
   end Find_Center;

   procedure Relocate (Grid : in Grids.Map;
                       Fixed_Light : in Fixed_Lights;
                       Grid_2 : out Grids.Map) is

      --  Rotates, flips and translates Grid to produce Grid_2 such that the
      --  Coordinates of the elements with Light_Ids 1 .. 3 are relocated to
      --  the coordinates specified in Fixed_Light;

      --  The rotations and flips of a square lattice, as the matrix
      --  X' = A * X + B * Y, Y' = C * X + D * Y.

      type Transforms is record
         A, B, C, D : Integer;
      end record; -- Transforms

      Transform_List : constant array (1 .. 8) of Transforms :=
        [(1, 0, 0, 1),    -- identity
         (0, -1, 1, 0),   -- rotate 90
         (-1, 0, 0, -1),  -- rotate 180
         (0, 1, -1, 0),   -- rotate 270
         (-1, 0, 0, 1),   -- flip X
         (1, 0, 0, -1),   -- flip Y
         (0, 1, 1, 0),    -- transpose
         (0, -1, -1, 0)]; -- anti-transpose

      function Locate (Light_Id : in Light_Ids) return Coordinates is

         G : Grids.Cursor := First (Grid);

      begin -- Locate
         while Element (G) /= Light_Id loop
            Next (G);
         end loop; -- Element (G) /= Light_Id
         return Key (G);
      end Locate;

      function Apply (T : in Transforms;
                      P : in Coordinates;
                      DX, DY : in Integer) return Coordinates is
        ((X => T.A * P.X + T.B * P.Y + DX, Y => T.C * P.X + T.D * P.Y + DY));

      P1 : constant Coordinates := Locate (1);
      DX, DY : Integer;

   begin -- Relocate
      Clear (Grid_2);
      for T of Transform_List loop
         --  Translation which takes light 1 to its fixed position
         DX := Fixed_Light (1).X - (T.A * P1.X + T.B * P1.Y);
         DY := Fixed_Light (1).Y - (T.C * P1.X + T.D * P1.Y);
         if Apply (T, Locate (2), DX, DY) = Fixed_Light (2) and then
           Apply (T, Locate (3), DX, DY) = Fixed_Light (3)
         then
            for G in Iterate (Grid) loop
               Insert (Grid_2, Apply (T, Key (G), DX, DY), Element (G));
            end loop; -- G in Iterate (Grid)
            return;
         end if; -- Apply (T, Locate (2), DX, DY) = Fixed_Light (2) ...
      end loop; -- T of Transform_List
      raise Data_Error with "No orientation fits the fixed lights";
   end Relocate;

   function Part_Two (Grid_2 : in Grids.Map;
                      To_Find : in Light_Ids) return Coordinates is

      G : Grids.Cursor := First (Grid_2);

   begin -- Part_Two
      while Element (G) /= To_Find loop
         Next (G);
      end loop; --  Element (G) /= To_Find
      return Key (G);
   end Part_Two;

   Light_Store : Light_Stores.Map;
   Grid, Grid_2 : Grids.Map;
   Fixed_Light : Fixed_Lights;
   To_Find : Light_Ids;

begin -- December_06
   Read_Input (Light_Store, Fixed_Light, To_Find);
   Complete (Light_Store);
   Build (Light_Store, Grid);
   Put_Line ("Part One :" & Find_Center (Grid)'Img);
   Put_CPU_Time;
   Relocate (Grid, Fixed_Light, Grid_2);
   Put_Line ("Part Two :" & Part_Two (Grid_2, To_Find)'Img);
   Put_CPU_Time;
end December_06;
